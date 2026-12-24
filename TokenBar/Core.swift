import AppKit
import SwiftUI

typealias J = [String: Any]
let home = FileManager.default.homeDirectoryForCurrentUser
let support = home.appendingPathComponent(
  Bundle.main.bundleIdentifier == "local.filippo.TokenBar"
    ? "Library/Application Support/TokenBar" : "Library/Application Support/TokenBar Beta")
func json(_ d: Data) -> J { (try? JSONSerialization.jsonObject(with: d) as? J) ?? [:] }
struct Quota: Codable {
  var source = "Registro"
  var stale: Bool { Date().timeIntervalSince(seen) > 960 }
  var minutes: Int, used: Double, reset: Date, seen: Date
  var label: String {
    minutes % 1440 == 0
      ? "\(minutes/1440) giorni" : minutes % 60 == 0 ? "\(minutes/60) ore" : "\(minutes) min"
  }
  var percent: String { used > 0 && used < 1 ? "<1%" : "\(Int(used))%" }
}
struct Counts {
  var input = 0, output = 0, cache = 0
  var total: Int { input + output }
  mutating func add(_ n: Counts) {
    input += n.input
    output += n.output
    cache += n.cache
  }
}
struct Meter {
  var days = [Date: Int](), hours = [Int: Int]()
  var today = Counts(), week = Counts(), limits = [Int: Quota]()
  var active: [Quota] {
    limits.values.filter { $0.reset > Date() }.sorted { $0.minutes < $1.minutes }
  }
  mutating func record(_ q: Quota) {
    guard q.used.isFinite, (0...100).contains(q.used), q.minutes > 0 else { return }
    if limits[q.minutes]?.seen ?? .distantPast <= q.seen { limits[q.minutes] = q }
  }
}
struct Snapshot {
  var providers: [Int] {
    meters.indices.filter {
      meters[$0].week.total > 0 || meters[$0].today.total > 0 || !meters[$0].active.isEmpty
    }
  }
  var menuTitle: String { menuFace.full }
  var menuFace: MenuFace {
    MenuFace.token(
      providers.map { i in
        let m = meters[i]
        let value =
          m.active.max { $0.used < $1.used }.map { ($0.stale ? "~" : "") + $0.percent }
          ?? compact(m.today.total)
        return (i == 0 ? "CX" : "CL", value)
      })
  }
  var emptyText: String {
    checked == nil
      ? "Lettura dei registri in corso…"
      : "Nessun consumo recente. Avvia una sessione o aggiorna le quote."
  }

  var meters = [Meter(), Meter()], checked: Date?, errors = false
}
struct Cursor {
  var offset: UInt64 = 0
  var last: Counts?
}
final class Reader {
  var positions = [URL: Cursor](), seen = Set<String>(), state = Snapshot()
  let iso = ISO8601DateFormatter(), simple = ISO8601DateFormatter()
  var today = Date.distantPast, start = Date.distantPast
  init() { iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds] }
  func parse(_ j: J, _ i: Int, _ cursor: inout Cursor) {
    guard let stamp = j["timestamp"] as? String,
      let t = iso.date(from: stamp) ?? simple.date(from: stamp)
    else { return }
    var n = Counts()
    if i == 0 {
      guard j["type"] as? String == "event_msg", let p = j["payload"] as? J,
        p["type"] as? String == "token_count"
      else { return }
      if let r = p["rate_limits"] as? J, (r["limit_id"] as? String ?? "codex") == "codex" {
        for k in ["primary", "secondary"] {
          if let q = r[k] as? J, let pct = q["used_percent"] as? Double,
            let m = q["window_minutes"] as? Int, let end = q["resets_at"] as? Double
          {
            state.meters[i].record(
              Quota(minutes: m, used: pct, reset: Date(timeIntervalSince1970: end), seen: t))
          }
        }
      }
      guard let info = p["info"] as? J, let u = info["total_token_usage"] as? J,
        let a = u["input_tokens"] as? Int, let b = u["output_tokens"] as? Int
      else { return }
      let total = Counts(input: a, output: b, cache: u["cached_input_tokens"] as? Int ?? 0)
      let prev = cursor.last ?? Counts()
      cursor.last = total
      if a < prev.input || b < prev.output { return }
      n = Counts(
        input: a - prev.input, output: b - prev.output, cache: max(0, total.cache - prev.cache))
      guard seen.insert("o" + stamp + "-\(a)-\(b)").inserted else { return }
    } else {
      guard j["type"] as? String == "assistant", let msg = j["message"] as? J,
        let u = msg["usage"] as? J, let id = msg["id"] as? String, seen.insert("a" + id).inserted
      else { return }
      n.cache = u["cache_read_input_tokens"] as? Int ?? 0
      n.input =
        (u["input_tokens"] as? Int ?? 0) + (u["cache_creation_input_tokens"] as? Int ?? 0) + n.cache
      n.output = u["output_tokens"] as? Int ?? 0
    }
    if t >= start {
      state.meters[i].week.add(n)
      state.meters[i].days[Calendar.current.startOfDay(for: t), default: 0] += n.total
    }
    if t >= today {
      state.meters[i].today.add(n)
      state.meters[i].hours[Calendar.current.component(.hour, from: t), default: 0] += n.total
    }
  }
  func read(_ url: URL, _ i: Int) throws {
    var c = positions[url] ?? Cursor()
    let h = try FileHandle(forReadingFrom: url)
    defer { try? h.close() }
    try h.seek(toOffset: c.offset)
    var pending = Data()
    while let chunk = try h.read(upToCount: 1024 * 1024), !chunk.isEmpty {
      pending.append(chunk)
      let consumed = pending.withUnsafeBytes { (buf: UnsafeRawBufferPointer) -> Int in
        let base = buf.baseAddress!
        var pos = 0
        while pos < buf.count, let end = memchr(base + pos, 10, buf.count - pos) {
          let len = base.distance(to: end) - pos
          if wanted((base + pos).assumingMemoryBound(to: CChar.self), len, Int32(i)) != 0 {
            parse(json(Data(bytes: base + pos, count: len)), i, &c)
          }
          pos += len + 1
        }
        return pos
      }
      c.offset += UInt64(consumed)
      pending.removeFirst(consumed)
    }
    positions[url] = c
  }
  func config() -> J {
    guard let d = try? Data(contentsOf: home.appendingPathComponent(".claude.json")) else {
      return [:]
    }
    return json(d)
  }
  func loadClaude() {
    let cfg = config()
    guard let cache = cfg["cachedUsageUtilization"] as? J, let ms = cache["fetchedAtMs"] as? Double,
      let id = cache["accountUuid"] as? String,
      id == (cfg["oauthAccount"] as? J)?["accountUuid"] as? String,
      let data = cache["utilization"] as? J
    else { return }
    for (k, m) in [("five_hour", 300), ("seven_day", 10080)] {
      if let row = data[k] as? J, let pct = row["utilization"] as? Double,
        let str = row["resets_at"] as? String,
        let reset = simple.date(from: str) ?? iso.date(from: str)
      {
        state.meters[1].record(
          Quota(
            source: "Claude CLI", minutes: m, used: pct, reset: reset,
            seen: Date(timeIntervalSince1970: ms / 1000)))
      }
    }
  }
  func scan() -> Snapshot {
    let day = Calendar.current.startOfDay(for: Date())
    if day != today {
      today = day
      start = Calendar.current.date(byAdding: .day, value: -6, to: day)!
      state = Snapshot()
      positions.removeAll()
      seen.removeAll()
    }
    state.errors = false
    for (i, path) in [".codex/sessions", ".claude/projects"].enumerated() {
      guard FileManager.default.fileExists(atPath: home.appendingPathComponent(path).path) else {
        if state.meters[i].week.total > 0 || !state.meters[i].limits.isEmpty {
          state.meters[i] = Meter()
          positions = positions.filter {
            !$0.key.path.hasPrefix(home.appendingPathComponent(path).path + "/")
          }
          seen = seen.filter { !$0.hasPrefix(i == 0 ? "o" : "a") }
        }
        continue
      }
      let keys: [URLResourceKey] = [
        .contentModificationDateKey, .fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey,
      ]
      guard
        let files = FileManager.default.enumerator(
          at: home.appendingPathComponent(path), includingPropertiesForKeys: keys)
      else {
        state.errors = true
        continue
      }
      for case let file as URL in files where file.pathExtension == "jsonl" {
        guard let v = try? file.resourceValues(forKeys: Set(keys)), v.isRegularFile == true,
          v.isSymbolicLink != true, (v.contentModificationDate ?? .distantPast) >= start,
          let size = v.fileSize, UInt64(size) > (positions[file]?.offset ?? 0)
        else { continue }
        do { try read(file, i) } catch { state.errors = true }
      }
    }
    state.meters[1].limits.removeAll()
    if let d = try? Data(contentsOf: support.appendingPathComponent("limits.json")) {
      let j = json(d)
      for (k, m) in [("five_hour", 300), ("seven_day", 10080)] {
        if let r = j[k] as? J, let used = r["used"] as? Double, let end = r["end"] as? Double,
          let t = j["time"] as? Double
        {
          state.meters[1].record(
            Quota(
              source: "Claude Code", minutes: m, used: used,
              reset: Date(timeIntervalSince1970: end), seen: Date(timeIntervalSince1970: t)))
        }
      }
    }
    loadClaude()
    state.checked = Date()
    return state
  }
}
func compact(_ n: Int) -> String {
  for (size, suffix) in [(1_000_000_000, " mld"), (1_000_000, " mln"), (1000, " mila")]
  where n >= size {
    return String(format: "%.2f", Double(n) / Double(size)).replacingOccurrences(of: ".", with: ",")
      + suffix
  }
  return String(n)
}
func clock(_ t: Date) -> String {
  let df = DateFormatter()
  df.locale = Locale(identifier: "it_IT")
  df.dateFormat = Calendar.current.isDateInToday(t) ? "HH:mm" : "d MMM HH:mm"
  return df.string(from: t)
}
final class Model: ObservableObject {
  @Published var snapshot = Snapshot()
  @Published var messages = ["", ""]
  @Published var loading = [false, false]
  @Published var history = History()
  @Published var notice = ""
  var action: ((String) -> Void)?
  @Published var costs = "Da collegare"
  var secret = "", generation = 0, fetching = false
  func connect(_ key: String) {
    generation += 1
    secret = key
    fetching = false
    costs = "Da collegare"
    fetch()
  }
  func fetch() {
    guard !secret.isEmpty, !fetching else { return }
    fetching = true
    let token = generation
    let key = secret
    if costs == "Da collegare" { costs = "Aggiornamento…" }
    Task { @MainActor in
      var cal = Calendar(identifier: .gregorian)
      cal.timeZone = TimeZone(secondsFromGMT: 0)!
      let now = Date()
      let iso = ISO8601DateFormatter()
      let start = cal.dateInterval(of: .month, for: now)!.start
      var page: String?
      var sum = 0.0
      let session = URLSession(configuration: .ephemeral)
      defer {
        session.invalidateAndCancel()
        if token == generation { fetching = false }
      }
      do {
        repeat {
          var url = URLComponents(string: "https://api.anthropic.com/v1/organizations/cost_report")!
          var items = [
            URLQueryItem(name: "starting_at", value: iso.string(from: start)),
            URLQueryItem(name: "ending_at", value: iso.string(from: now)),
            URLQueryItem(name: "limit", value: "31"),
          ]
          if let p = page { items.append(URLQueryItem(name: "page", value: p)) }
          url.queryItems = items
          var request = URLRequest(url: url.url!)
          request.setValue(key, forHTTPHeaderField: "x-api-key")
          request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
          let (data, response) = try await session.data(for: request, delegate: NoRedirect())
          guard generation == token else { return }
          let code = (response as? HTTPURLResponse)?.statusCode ?? 0
          guard code == 200 else {
            costs = "Errore HTTP \(code)"
            return
          }
          let body = json(data)
          guard let days = body["data"] as? [J] else { throw URLError(.cannotParseResponse) }
          for day in days {
            guard let rows = day["results"] as? [J] else { throw URLError(.cannotParseResponse) }
            for row in rows {
              guard let amount = row["amount"] as? String, let cents = Double(amount) else {
                throw URLError(.cannotParseResponse)
              }
              sum += cents
            }
          }
          page = body["next_page"] as? String
          if body["has_more"] as? Bool == true && page == nil {
            throw URLError(.cannotParseResponse)
          }
        } while page != nil
        costs = String(format: "%.2f USD", sum / 100).replacingOccurrences(of: ".", with: ",")
      } catch { if generation == token { costs = "Report non disponibile" } }
    }
  }
}
final class NoRedirect: NSObject, URLSessionTaskDelegate {
  func urlSession(
    _ session: URLSession, task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse, newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) { completionHandler(nil) }
}
