import AppKit
import CoreServices
import SwiftUI

typealias J = [String: Any]
let home = FileManager.default.homeDirectoryForCurrentUser
let support = home.appendingPathComponent(
  Bundle.main.bundleIdentifier == "local.filippo.TokenBar"
    ? "Library/Application Support/TokenBar" : "Library/Application Support/TokenBar Beta")
func json(_ d: Data) -> J { (try? JSONSerialization.jsonObject(with: d) as? J) ?? [:] }
struct Quota: Codable {
  var source = NSLocalizedString("Registro", comment: "")
  var stale: Bool { Date().timeIntervalSince(seen) > 960 }
  var minutes: Int, used: Double, reset: Date, seen: Date
  var label: String {
    minutes % 1440 == 0
      ? String(format: NSLocalizedString("%@ giorni", comment: ""), "\(minutes/1440)")
      : minutes % 60 == 0
        ? String(format: NSLocalizedString("%@ ore", comment: ""), "\(minutes/60)")
        : "\(minutes) min"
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
      ? NSLocalizedString("Lettura dei registri in corso…", comment: "")
      : NSLocalizedString(
        "Nessun consumo recente. Avvia una sessione o aggiorna le quote.", comment: "")
  }

  var meters = [Meter(), Meter()], checked: Date?, errors = false
}
struct Cursor {
  var offset: UInt64 = 0
  var last: Counts?
}
// The event callback and scan() run on the same serial reader queue.
// A missing stream or dropped events always fall back to a complete directory walk.
final class LogChanges {
  private var stream: FSEventStreamRef?
  private var paths = Set<String>()
  private var reconcile = true
  private var lastWalk = -Double.infinity

  func start(_ roots: [URL], queue: DispatchQueue) {
    var context = FSEventStreamContext(
      version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil,
      copyDescription: nil)
    let flags = kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagWatchRoot
    guard
      let s = FSEventStreamCreate(
        nil,
        { _, context, count, raw, flags, _ in
          guard let context else { return }
          let changes = Unmanaged<LogChanges>.fromOpaque(context).takeUnretainedValue()
          let files = raw.assumingMemoryBound(to: UnsafePointer<CChar>.self)
          for i in 0..<count {
            let f = Int(flags[i])
            if f
              & (kFSEventStreamEventFlagMustScanSubDirs | kFSEventStreamEventFlagRootChanged
                | kFSEventStreamEventFlagItemIsDir) != 0 || changes.paths.count >= 1024
            {
              changes.reconcile = true
            } else if !changes.reconcile {
              let path = String(cString: files[i])
              if path.hasSuffix(".jsonl") { changes.paths.insert(path) }
            }
          }
        }, &context, roots.map(\.path) as CFArray,
        FSEventStreamEventId(kFSEventStreamEventIdSinceNow), 0.35, FSEventStreamCreateFlags(flags))
    else { return }
    FSEventStreamSetDispatchQueue(s, queue)
    if FSEventStreamStart(s) {
      stream = s
    } else {
      FSEventStreamInvalidate(s)
      FSEventStreamRelease(s)
    }
  }
  func take(force: Bool) -> Set<String>? {
    defer {
      paths.removeAll()
      reconcile = false
    }
    let now = ProcessInfo.processInfo.systemUptime
    if stream == nil || force || reconcile || now - lastWalk >= 300 {
      lastWalk = now
      return nil
    }
    return paths
  }
  func retry() { reconcile = true }
  deinit {
    if let s = stream {
      FSEventStreamStop(s)
      FSEventStreamInvalidate(s)
      FSEventStreamRelease(s)
    }
  }
}
final class Reader {
  let changes = LogChanges()
  let roots = [
    home.appendingPathComponent(".codex/sessions"), home.appendingPathComponent(".claude/projects"),
  ]
  var configStamp: Date?
  var cachedLimits = [Int: Quota]()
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
  // Share one growable buffer across the entire scan, including large unrelated records.
  private var lineBuffer: UnsafeMutablePointer<CChar>?
  private var capacity = 0
  private func releaseBuffer() {
    free(lineBuffer)
    lineBuffer = nil
    capacity = 0
  }
  deinit { releaseBuffer() }
  func read(_ url: URL, _ i: Int) throws {
    var c = positions[url] ?? Cursor()
    // Only materialize matching events as Foundation objects.
    guard let stream = fopen(url.path, "r") else { throw CocoaError(.fileReadUnknown) }
    defer { fclose(stream) }
    guard fseeko(stream, off_t(c.offset), SEEK_SET) == 0 else { throw CocoaError(.fileReadUnknown) }
    while true {
      let length = getline(&lineBuffer, &capacity, stream)
      guard length > 0, let line = lineBuffer else { break }
      // The writer may still be appending. Retry this record at the next update.
      guard line[length - 1] == 10 else { break }
      if wanted(line, length - 1, Int32(i)) != 0 {
        autoreleasepool { parse(json(Data(bytes: line, count: length - 1)), i, &c) }
      }
      c.offset += UInt64(length)
    }
    guard ferror(stream) == 0 else { throw CocoaError(.fileReadUnknown) }
    positions[url] = c
  }
  func config() -> J {
    guard let d = try? Data(contentsOf: home.appendingPathComponent(".claude.json")) else {
      return [:]
    }
    return json(d)
  }
  func loadClaude() {
    let url = home.appendingPathComponent(".claude.json")
    let stamp = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
      .contentModificationDate
    if let stamp, stamp == configStamp {
      for q in cachedLimits.values { state.meters[1].record(q) }
      return
    }
    cachedLimits.removeAll()
    configStamp = nil
    let cfg = config()
    if !cfg.isEmpty { configStamp = stamp }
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
        let q = Quota(
          source: "Claude CLI", minutes: m, used: pct, reset: reset,
          seen: Date(timeIntervalSince1970: ms / 1000))
        cachedLimits[m] = q
        state.meters[1].record(q)
      }
    }
  }
  func scan(force: Bool = false) -> Snapshot {
    defer { releaseBuffer() }
    let day = Calendar.current.startOfDay(for: Date())
    let changed = changes.take(force: force || day != today)
    if day != today {
      today = day
      start = Calendar.current.date(byAdding: .day, value: -6, to: day)!
      state = Snapshot()
      positions.removeAll()
      seen.removeAll()
    }
    state.errors = false
    for (i, root) in roots.enumerated() {
      guard FileManager.default.fileExists(atPath: root.path) else {
        if state.meters[i].week.total > 0 || !state.meters[i].limits.isEmpty {
          state.meters[i] = Meter()
          positions = positions.filter {
            !$0.key.path.hasPrefix(root.path + "/")
          }
          seen = seen.filter { !$0.hasPrefix(i == 0 ? "o" : "a") }
        }
        continue
      }
      let keys: [URLResourceKey] = [
        .contentModificationDateKey, .fileSizeKey, .isRegularFileKey, .isSymbolicLinkKey,
      ]
      let properties = Set(keys)
      func inspect(_ file: URL) {
        guard let v = try? file.resourceValues(forKeys: properties), v.isRegularFile == true,
          v.isSymbolicLink != true,
          (v.contentModificationDate ?? .distantPast) >= start, let size = v.fileSize
        else { return }
        if let c = positions[file], UInt64(size) < c.offset { positions[file] = nil }
        guard UInt64(size) > (positions[file]?.offset ?? 0) else { return }
        do { try autoreleasepool { try read(file, i) } } catch {
          state.errors = true
          changes.retry()
        }
      }
      if let changed {
        for path in changed where path.hasPrefix(root.path + "/") {
          let file = URL(fileURLWithPath: path)
          guard file.resolvingSymlinksInPath().path == file.path else { continue }
          inspect(file)
        }
      } else if let files = FileManager.default.enumerator(
        at: root, includingPropertiesForKeys: keys)
      {
        for case let file as URL in files where file.pathExtension == "jsonl" { inspect(file) }
      } else {
        state.errors = true
        changes.retry()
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
  for (size, suffix) in [
    (1_000_000_000, NSLocalizedString(" mld", comment: "")),
    (1_000_000, NSLocalizedString(" mln", comment: "")),
    (1000, NSLocalizedString(" mila", comment: "")),
  ]
  where n >= size {
    return String(format: "%.2f", Double(n) / Double(size)).replacingOccurrences(
      of: ".", with: Locale.current.decimalSeparator ?? ".")
      + suffix
  }
  return String(n)
}
func clock(_ t: Date) -> String {
  let df = DateFormatter()
  df.locale = Locale.autoupdatingCurrent
  df.dateFormat = Calendar.current.isDateInToday(t) ? "HH:mm" : "d MMM HH:mm"
  return df.string(from: t)
}
final class Model: ObservableObject {
  var snapshot = Snapshot()
  @Published var messages = ["", ""]
  @Published var loading = [false, false]
  @Published var history = History()
  @Published var notice = ""
  var action: ((String) -> Void)?
  @Published var costs = NSLocalizedString("Da collegare", comment: "")
  var secret = "", generation = 0, fetching = false
  func connect(_ key: String) {
    generation += 1
    secret = key
    fetching = false
    costs = NSLocalizedString("Da collegare", comment: "")
    fetch()
  }
  func fetch() {
    guard !secret.isEmpty, !fetching else { return }
    fetching = true
    let token = generation
    let key = secret
    if costs == NSLocalizedString("Da collegare", comment: "") {
      costs = NSLocalizedString("Aggiornamento…", comment: "")
    }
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
            costs = String(format: NSLocalizedString("Errore HTTP %@", comment: ""), "\(code)")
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
        costs = String(format: "%.2f USD", sum / 100).replacingOccurrences(
          of: ".", with: Locale.current.decimalSeparator ?? ".")
      } catch {
        if generation == token { costs = NSLocalizedString("Report non disponibile", comment: "") }
      }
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
