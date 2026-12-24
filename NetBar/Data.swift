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
  String(format: "%.*f", decimals, n).replacingOccurrences(of: ".", with: ",")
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
    let bands = [1: "2,4 GHz", 2: "5 GHz", 3: "6 GHz"]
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
struct AppTraffic: Identifiable {
  let id: String, flow: Flow
  static func parse(_ raw: String) -> [Self] {
    let sections = raw.components(separatedBy: ",bytes_in,bytes_out")
    guard sections.count >= 3, let last = sections.last else { return [] }
    var totals = [String: Flow]()
    for line in last.split(separator: "\n") {
      var cols = line.split(separator: ",", omittingEmptySubsequences: false)
      if cols.last == "" { cols.removeLast() }
      guard cols.count >= 3, let up = Double(cols.removeLast()),
        let down = Double(cols.removeLast()), down >= 0, up >= 0, down + up > 0
      else { continue }
      let name = cols.joined(separator: ",").replacingOccurrences(
        of: "[.][0-9]+$", with: "", options: .regularExpression)
      totals[name] = (totals[name] ?? Flow()) + Flow(down: down, up: up)
    }
    return totals.map { Self(id: $0.key, flow: $0.value) }.sorted { $0.flow.total > $1.flow.total }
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
  @Published var link = "Offline"
  @Published var local: String?
  @Published var wifi = WiFi()
  @Published var rate = Flow()
  @Published var samples = [Flow]()
  @Published var ping: String?
  @Published var external: String?
  @Published var speed: Flow?
  @Published var busy = ""
  @Published var note = ""
  @Published var tab = 0
  @Published var apps = [AppTraffic]()
  @Published var scanning = false
  @Published var now = Date()
  let monitor = NWPathMonitor(), queue = DispatchQueue(label: "netbar.metrics", qos: .utility)
  var ledger = Ledger(), meter = Meter(), iteration = 0, epoch = 0
  var onChange: () -> Void = {}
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
    epoch += 1
    id = next
    local = address
    link =
      device == nil
      ? "Offline"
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
    iteration += 1
    now = Date()
    if !id.isEmpty,
      let (total, current) = meter.record(
        id, ProcessInfo.processInfo.systemUptime, sampleTraffic(id))
    {
      rate = current
      ledger.add(total, at: now)
      dirty = true
    } else {
      rate = Flow()
    }
    samples.append(rate)
    if samples.count > 60 { samples.removeFirst() }
    if iteration % 15 == 0 { save() }
    if !isVisible() && !apps.isEmpty { apps = [] }
    if isVisible() {
      if iteration % 5 == 0 { details() }
      if tab == 1 && iteration % 3 == 0 { scanApps() }
    }
    onChange()
  }
  func save() {
    guard dirty else { return }
    do {
      try FileManager.default.createDirectory(
        at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
      try JSONEncoder().encode(ledger.days).write(to: file, options: .atomic)
      dirty = false
    } catch { note = "Salvataggio dei consumi non riuscito" }
  }
  func scanApps() {
    guard !scanning, !id.isEmpty, isVisible(), tab == 1 else { return }
    scanning = true
    let version = epoch
    DispatchQueue.global(qos: .utility).async {
      let data = runCommand(
        "/usr/bin/nettop", ["-P", "-n", "-x", "-L", "2", "-d", "-J", "bytes_in,bytes_out"],
        timeout: 5)
      let rows = AppTraffic.parse(data ?? "")
      DispatchQueue.main.async {
        self.scanning = false
        if self.epoch == version && self.isVisible() && self.tab == 1 {
          self.apps = rows
          if data == nil { self.note = "Traffico per app non disponibile" }
        }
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
            if !valid { self.note = "IP pubblico non disponibile" }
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
          if self.ping == nil { self.note = "Nessuna risposta al ping" }
        } else {
          self.speed = speedResult(result ?? "")
          if self.speed == nil { self.note = "Test non riuscito. Riprova." }
        }
      }
    }
  }
}
