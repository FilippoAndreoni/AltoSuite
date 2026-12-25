import AppKit
import CoreWLAN
import Network
import ServiceManagement
import SwiftUI

struct Flow: Codable, Equatable {
  var down: Double = 0, up: Double = 0
  static func + (a: Self, b: Self) -> Self { Self(down: a.down + b.down, up: a.up + b.up) }
  var total: Double { down + up }
  func rate(_ seconds: Double) -> Self { Self(down: down / seconds, up: up / seconds) }
}
struct Meter {
  var previous: (String, Double, NetCount)?
  mutating func record(_ id: String, _ t: Double, _ c: NetCount) -> (Flow, Flow)? {
    defer { previous = c.valid == 1 ? (id, t, c) : nil }
    guard let (last, time, old) = previous, id == last, c.valid == 1, t > time, t - time < 12,
      c.down >= old.down, c.up >= old.up
    else { return nil }
    let delta = Flow(down: Double(c.down - old.down), up: Double(c.up - old.up))
    return (delta, delta.rate(t - time))
  }
}
func value(_ n: Double, _ decimals: Int = 1) -> String {
  String(format: "%.*f", decimals, n).replacingOccurrences(
    of: ".", with: Locale.current.decimalSeparator ?? ".")
}
func amount(_ n: Double, rate: Bool = false, bits: Bool = false) -> String {
  let units = bits ? ["b", "kb", "Mb", "Gb", "Tb"] : ["B", "kB", "MB", "GB", "TB"]
  var v = n * (bits ? 8 : 1)
  var i = 0
  while v >= 1000 && i < 4 {
    v /= 1000
    i += 1
  }
  return value(v, i == 0 || v >= 100 ? 0 : 1) + " " + units[i] + (rate ? "/s" : "")
}
struct Ledger {
  var days: [String: Flow] = [:]
  var calendar = Calendar.current
  func key(_ d: Date) -> String {
    let c = calendar.dateComponents([.year, .month, .day], from: d)
    return String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!)
  }
  mutating func add(_ f: Flow, at d: Date) {
    let k = key(d)
    if days[k] == nil {
      let cutoff = key(calendar.date(byAdding: .day, value: -30, to: d)!)
      days = days.filter { $0.key >= cutoff && $0.key <= k }
    }
    days[k] = (days[k] ?? Flow()) + f
  }
  func sum(_ count: Int, now: Date = Date()) -> Flow {
    (0..<count).reduce(Flow()) { a, i in
      a + (days[key(calendar.date(byAdding: .day, value: -i, to: now)!)] ?? Flow())
    }
  }
}
struct WiFi {
  var db: Int?, band: String?, channel: Int?, link: Double?
  static func current(_ id: String) -> Self {
    guard let wifi = CWWiFiClient.shared().interface(withName: id) else { return Self() }
    let signal = wifi.rssiValue()
    let c = wifi.wlanChannel()
    let rate = wifi.transmitRate()
    let bands = [1: value(2.4) + " GHz", 2: "5 GHz", 3: "6 GHz"]
    return Self(
      db: signal < 0 ? signal : nil, band: bands[Int(c?.channelBand.rawValue ?? 0)],
      channel: c?.channelNumber, link: rate > 0 ? rate : nil)
  }
}
func ipAddress(_ id: String) -> String? {
  var start: UnsafeMutablePointer<ifaddrs>?
  guard getifaddrs(&start) == 0, let first = start else { return nil }
  defer { freeifaddrs(start) }
  var ipv6: String?
  for p in sequence(first: first, next: { $0.pointee.ifa_next }) {
    let a = p.pointee
    guard String(cString: a.ifa_name) == id, let addr = a.ifa_addr else { continue }
    let family = Int32(addr.pointee.sa_family)
    guard family == AF_INET || family == AF_INET6 else { continue }
    var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
    if getnameinfo(
      addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST)
      == 0
    {
      let text = String(cString: host)
      if family == AF_INET { return text }
      if !text.hasPrefix("fe80:") { ipv6 = text }
    }
  }
  return ipv6
}
struct AppTraffic: Identifiable, Codable {
  let id: AppIdentity
  let flow: Flow
  static func sorted(_ totals: [AppIdentity: Flow]) -> [Self] {
    totals.map { Self(id: $0.key, flow: $0.value) }.sorted {
      $0.flow.total == $1.flow.total ? $0.id.name < $1.id.name : $0.flow.total > $1.flow.total
    }
  }
}

struct NetworkSnapshot {
  struct Entry {
    let name: String
    let bytes: Flow
  }
  let time: Double
  let entries: [ProcessKey: Entry]
  static func parse(_ raw: String, time: Double, key: (Int32) -> ProcessKey = ProcessKey.read)
    -> Self?
  {
    guard let header = raw.range(of: ",bytes_in,bytes_out", options: .backwards) else { return nil }
    var entries = [ProcessKey: Entry]()
    for line in raw[header.upperBound...].split(separator: "\n") {
      var cols = line.split(separator: ",", omittingEmptySubsequences: false)
      if cols.last == "" { cols.removeLast() }
      guard cols.count >= 3, let up = UInt64(cols.removeLast()),
        let down = UInt64(cols.removeLast())
      else { continue }
      let process = cols.joined(separator: ",")
      guard let dot = process.lastIndex(of: "."),
        let pid = Int32(process[process.index(after: dot)...]), pid > 0
      else { continue }
      entries[key(pid)] = Entry(
        name: String(process[..<dot]), bytes: Flow(down: Double(down), up: Double(up)))
    }
    return entries.isEmpty ? nil : Self(time: time, entries: entries)
  }

  func changes(since old: Self, identify: (Int32, String) -> AppIdentity = AppIdentity.identify)
    -> [AppTraffic]
  {
    guard time > old.time, time - old.time < 45 else { return [] }
    var totals = [AppIdentity: Flow]()
    for (key, current) in entries {
      let prior = old.entries[key]
      guard prior == nil || prior?.name == current.name else { continue }
      let before = prior?.bytes ?? Flow()
      let delta = Flow(
        down: max(0, current.bytes.down - before.down), up: max(0, current.bytes.up - before.up))
      guard delta.total > 0 else { continue }
      let app = identify(key.pid, current.name)
      totals[app] = (totals[app] ?? Flow()) + delta
    }
    return AppTraffic.sorted(totals)
  }
}

struct AppLedger: Codable {
  var days = [String: [AppTraffic]]()
  mutating func trim(_ now: Date) {
    let ledger = Ledger()
    let oldest = ledger.key(ledger.calendar.date(byAdding: .day, value: -29, to: now)!)
    let last = ledger.key(now)
    days = days.filter { $0.key >= oldest && $0.key <= last }
  }
  mutating func add(_ rows: [AppTraffic], at now: Date) {
    guard !rows.isEmpty else { return }
    let key = Ledger().key(now)
    if days[key] == nil { trim(now) }
    var totals = [AppIdentity: Flow]()
    for item in (days[key] ?? []) + rows {
      totals[item.id] = (totals[item.id] ?? Flow()) + item.flow
    }
    days[key] = AppTraffic.sorted(totals)
  }
  func sum(_ count: Int, now: Date) -> [AppTraffic] {
    let ledger = Ledger()
    let first = ledger.key(ledger.calendar.date(byAdding: .day, value: 1 - count, to: now)!)
    let last = ledger.key(now)
    var totals = [AppIdentity: Flow]()
    for (day, rows) in days where day >= first && day <= last {
      for item in rows { totals[item.id] = (totals[item.id] ?? Flow()) + item.flow }
    }
    return AppTraffic.sorted(totals)
  }
}
func runCommand(_ path: String, _ args: [String], timeout: Double) -> String? {
  let p = Process()
  let pipe = Pipe()
  p.executableURL = URL(fileURLWithPath: path)
  p.arguments = args
  p.standardOutput = pipe
  p.standardError = FileHandle.nullDevice
  p.standardInput = FileHandle.nullDevice
  p.environment = ["LC_ALL": "C", "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
  do { try p.run() } catch { return nil }
  let timeoutTask = DispatchWorkItem { if p.isRunning { p.terminate() } }
  DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: timeoutTask)
  let data = pipe.fileHandleForReading.readDataToEndOfFile()
  p.waitUntilExit()
  timeoutTask.cancel()
  return p.terminationStatus == 0 ? String(decoding: data, as: UTF8.self) : nil
}
func pingResult(_ text: String) -> String? {
  let values = text.components(separatedBy: "time=").dropFirst().compactMap {
    Double($0.prefix(while: { $0.isNumber || $0 == "." }))
  }
  return values.isEmpty ? nil : value(values.reduce(0, +) / Double(values.count)) + " ms"
}
func speedResult(_ text: String) -> Flow? {
  guard let d = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any] else {
    return nil
  }
  func number(_ k: String) -> Double? { (d[k] as? NSNumber)?.doubleValue }
  guard let down = number("dl_throughput").map({ $0 / 1e6 }) ?? number("downlink_capacity_mbps"),
    let up = number("ul_throughput").map({ $0 / 1e6 }) ?? number("uplink_capacity_mbps"), down > 0,
    up > 0
  else { return nil }
  return Flow(down: down, up: up)
}
final class NetModel: ObservableObject {
  @Published var id = ""
  @Published var link = NSLocalizedString("Offline", comment: "")
  @Published var local: String?
  @Published var wifi = WiFi()
  var rate = Flow()
  var samples = [Flow]()
  @Published var ping: String?
  @Published var external: String?
  @Published var speed: Flow?
  @Published var busy = ""
  @Published var note = ""
  @Published var tab = 0
  @Published var apps = [AppTraffic]()
  var scanning = false, unavailable = false
  var snapshot: NetworkSnapshot?
  var history = AppLedger(), historyDirty = false
  @Published var period = 1
  var live: Bool { isVisible() && tab == 1 && period == 0 }
  var historyFile: URL {
    file.deletingLastPathComponent().appendingPathComponent("applications.json")
  }
  var now = Date()
  let monitor = NWPathMonitor(), queue = DispatchQueue(label: "netbar.metrics", qos: .utility)
  var ledger = Ledger(), meter = Meter(), iteration = 0, epoch = 0
  var onChange: () -> Void = {}
  var panelOpen: () -> Bool = { false }
  var isVisible: () -> Bool = { false }
  var dirty = false
  let file = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    .appendingPathComponent("NetBar/usage.json")
  func start() {
    if let bytes = try? Data(contentsOf: file),
      let days = try? JSONDecoder().decode([String: Flow].self, from: bytes)
    {
      ledger.days = days
    }
    if let data = try? Data(contentsOf: historyFile),
      let stored = try? JSONDecoder().decode(AppLedger.self, from: data)
    {
      history = stored
      history.trim(Date())
      historyDirty = history.days.count != stored.days.count
    }
    monitor.pathUpdateHandler = { [weak self] path in
      let candidates = path.availableInterfaces.filter { path.usesInterfaceType($0.type) }
      let current =
        path.status == .satisfied
        ? candidates.first(where: {
          $0.type == .wifi || $0.type == .wiredEthernet || $0.type == .cellular
        }) ?? candidates.first : nil
      DispatchQueue.main.async { self?.switchTo(current) }
    }
    monitor.start(queue: queue)
  }
  func switchTo(_ device: NWInterface?) {
    let next = device?.name ?? ""
    let address = ipAddress(next)
    guard id != next || local != address else { return }
    resetScan()
    id = next
    local = address
    link =
      device == nil
      ? NSLocalizedString("Offline", comment: "")
      : device?.type == .wifi ? "Wi-Fi" : device?.type == .wiredEthernet ? "Ethernet" : next
    wifi = WiFi()
    rate = Flow()
    samples = []
    meter = Meter()
    ping = nil
    external = nil
    speed = nil
    apps = []
    note = ""
    details()
    scanApps()
    onChange()
  }
  func details() {
    guard !id.isEmpty else { return }
    let key = id
    let wlan = link == "Wi-Fi"
    let version = epoch
    queue.async {
      let w = wlan ? WiFi.current(key) : WiFi()
      let ip = ipAddress(key)
      DispatchQueue.main.async {
        if self.epoch == version {
          self.local = ip
          self.wifi = w
        }
      }
    }
  }
  func tick() {
    // Keep sampling even when the panel has no visible graphs to redraw.
    if panelOpen() { objectWillChange.send() }
    iteration += 1
    let instant = Date()
    if !Calendar.current.isDate(now, inSameDayAs: instant) {
      history.trim(instant)
      historyDirty = true
    }
    now = instant
    if !id.isEmpty,
      let (total, current) = meter.record(
        id, ProcessInfo.processInfo.systemUptime, sampleTraffic(id))
    {
      rate = current
      ledger.add(total, at: now)
      if total.total > 0 { dirty = true }
    } else {
      rate = Flow()
    }
    samples.append(rate)
    if samples.count > 60 { samples.removeFirst() }
    if iteration % 15 == 0 { save() }
    if !live && !apps.isEmpty { apps = [] }
    if iteration % (live ? 2 : 15) == 0 { scanApps() }
    if isVisible() {
      if iteration % 5 == 0 { details() }

    }
    onChange()
  }
  func save() {
    guard dirty || historyDirty else { return }
    do {
      try FileManager.default.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      if dirty {
        try JSONEncoder().encode(ledger.days).write(to: file, options: .atomic)
        dirty = false
      }
      if historyDirty {
        try JSONEncoder().encode(history).write(to: historyFile, options: .atomic)
        historyDirty = false
      }
    } catch { note = NSLocalizedString("Salvataggio dei consumi non riuscito", comment: "") }
  }
  func resetScan() {
    snapshot = nil
    apps = []
    epoch += 1
  }
  func scanApps() {
    guard !scanning, !id.isEmpty else { return }
    scanning = true
    let version = epoch
    let previous = snapshot
    queue.async {
      let result = autoreleasepool { () -> (NetworkSnapshot?, [AppTraffic]) in
        let text = runCommand(
          "/usr/bin/nettop", ["-P", "-n", "-x", "-L", "1", "-J", "bytes_in,bytes_out"], timeout: 5)
        let sample = text.flatMap {
          NetworkSnapshot.parse($0, time: ProcessInfo.processInfo.systemUptime)
        }
        return (sample, previous.flatMap { sample?.changes(since: $0) } ?? [])
      }
      DispatchQueue.main.async {
        self.scanning = false
        guard version == self.epoch else {
          self.scanApps()
          return
        }
        guard let sample = result.0 else {
          self.unavailable = true
          self.apps = []
          return
        }
        self.unavailable = false
        self.snapshot = sample
        if let previous {
          let elapsed = sample.time - previous.time
          if elapsed > 0 && elapsed < 45 {
            if !result.1.isEmpty {
              self.history.add(result.1, at: Date())
              self.historyDirty = true
            }
            if self.live && elapsed < 5 {
              self.apps = result.1.map { AppTraffic(id: $0.id, flow: $0.flow.rate(elapsed)) }
            }
          }
        }
        if self.isVisible() && self.tab == 1 { self.objectWillChange.send() }
      }
    }
  }
  func test(_ kind: String) {
    guard busy.isEmpty, !id.isEmpty else { return }
    busy = kind
    note = ""
    let version = epoch
    if kind == "ip" {
      var req = URLRequest(
        url: URL(string: "https://api64.ipify.org")!, cachePolicy: .reloadIgnoringLocalCacheData,
        timeoutInterval: 8)
      req.httpShouldHandleCookies = false
      let session = URLSession(configuration: .ephemeral)
      session.dataTask(with: req) { data, resp, _ in
        defer { session.finishTasksAndInvalidate() }
        let ip = String(decoding: data ?? Data(), as: UTF8.self).trimmingCharacters(
          in: .whitespacesAndNewlines)
        var v4 = in_addr()
        var v6 = in6_addr()
        let valid =
          (resp as? HTTPURLResponse)?.statusCode == 200
          && (inet_pton(AF_INET, ip, &v4) == 1 || inet_pton(AF_INET6, ip, &v6) == 1)
        DispatchQueue.main.async {
          self.busy = ""
          if self.epoch == version {
            self.external = valid ? ip : nil
            if !valid { self.note = NSLocalizedString("IP pubblico non disponibile", comment: "") }
          }
        }
      }.resume()
      return
    }
    DispatchQueue.global(qos: .utility).async {
      let result =
        kind == "ping"
        ? runCommand("/sbin/ping", ["-n", "-c", "3", "-W", "1500", "1.1.1.1"], timeout: 7)
        : runCommand("/usr/bin/networkQuality", ["-c", "-M", "20"], timeout: 35)
      DispatchQueue.main.async {
        self.busy = ""
        guard self.epoch == version else { return }
        if kind == "ping" {
          self.ping = pingResult(result ?? "")
          if self.ping == nil {
            self.note = NSLocalizedString("Nessuna risposta al ping", comment: "")
          }
        } else {
          self.speed = speedResult(result ?? "")
          if self.speed == nil {
            self.note = NSLocalizedString("Test non riuscito. Riprova.", comment: "")
          }
        }
      }
    }
  }
}
