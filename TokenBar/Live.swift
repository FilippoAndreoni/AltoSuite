import Foundation
import UserNotifications

struct History {
  var series = [[Quota](), [Quota]()]
  let file = support.appendingPathComponent("history-v2.json")
  init(load: Bool = true) {
    if load, let data = try? Data(contentsOf: file),
      let rows = try? JSONDecoder().decode([[Quota]].self, from: data), rows.count == 2
    {
      series = rows
    }
  }
  mutating func add(_ i: Int, _ q: Quota) -> Bool {
    guard q.reset > q.seen, q.seen <= Date().addingTimeInterval(60),
      q.seen > Date().addingTimeInterval(-8 * 86400)
    else { return false }
    if let last = series[i].last(where: { $0.minutes == q.minutes }),
      last.seen >= q.seen
        || (last.used == q.used && last.reset == q.reset
          && q.seen.timeIntervalSince(last.seen) < 60)
    {
      return false
    }
    series[i].removeAll { $0.seen < Date().addingTimeInterval(-8 * 86400) }
    series[i].append(q)
    return true
  }
  func save() { try? JSONEncoder().encode(series).write(to: file, options: .atomic) }
  func trend(_ i: Int, _ q: Quota) -> String {
    if q.used >= 100 { return NSLocalizedString("Limite raggiunto", comment: "") }
    if q.stale { return NSLocalizedString("Stima sospesa · dati vecchi", comment: "") }
    let period: Double = q.minutes > 1440 ? 86400 : 3600
    let points = series[i].filter {
      $0.minutes == q.minutes && abs($0.reset.timeIntervalSince(q.reset)) < 60
        && q.seen.timeIntervalSince($0.seen) <= period && $0.seen <= q.seen
    }
    guard let first = points.first, points.count >= 3, q.seen.timeIntervalSince(first.seen) >= 600,
      q.used >= first.used
    else { return NSLocalizedString("Stima dopo almeno 10 min di rilevazioni", comment: "") }
    let rate = (q.used - first.used) * 3600 / q.seen.timeIntervalSince(first.seen)
    if rate == 0 { return NSLocalizedString("Consumo stabile nel periodo osservato", comment: "") }
    let end = q.seen.addingTimeInterval((100 - q.used) / rate * 3600)
    let speed = String(format: "%.2f", rate).replacingOccurrences(
      of: ".", with: Locale.current.decimalSeparator ?? ".")
    return speed + NSLocalizedString(" punti %/h · ", comment: "")
      + (end >= q.reset
        ? NSLocalizedString("Entro la quota al rinnovo", comment: "")
        : end <= Date()
          ? NSLocalizedString("Verifica la quota", comment: "")
          : NSLocalizedString("Fine stimata ", comment: "") + clock(end))
  }
}
func thresholds(_ previous: Int, _ value: Double) -> Int? {
  [80, 90, 100].last { Int(value) >= $0 && $0 > previous }
}
func notify(_ i: Int, _ q: Quota) {
  let d = UserDefaults.standard
  guard d.bool(forKey: "alerts"), !q.stale else { return }
  let key = "alert-\(i)-\(q.minutes)"
  let old =
    d.double(forKey: key + "reset") == q.reset.timeIntervalSince1970 ? d.integer(forKey: key) : 0
  guard let level = thresholds(old, q.used) else { return }
  let content = UNMutableNotificationContent()
  content.title =
    (i == 0 ? "Codex" : "Claude") + " · " + q.percent
    + NSLocalizedString(" utilizzato", comment: "")
  content.body =
    String(
      format: NSLocalizedString("Soglia del %@%% · %@ · rinnovo ", comment: ""), "\(level)",
      "\(q.label)") + clock(q.reset)
  let req = UNNotificationRequest(identifier: key + "-\(level)", content: content, trigger: nil)
  d.set(q.reset.timeIntervalSince1970, forKey: key + "reset")
  d.set(level, forKey: key)
  UNUserNotificationCenter.current().add(req) { error in if error != nil { d.set(old, forKey: key) }
  }
}
enum ProbeError: Error { case missing, invalid, timeout }
#if arch(x86_64)
  let brewDirs = ["/usr/local/bin", "/opt/homebrew/bin"]
#else
  let brewDirs = ["/opt/homebrew/bin", "/usr/local/bin"]
#endif
func cliPath(_ tool: String) throws -> String {
  let fm = FileManager.default
  guard ["codex", "claude"].contains(tool) else { throw ProbeError.missing }
  func valid(_ path: String) -> Bool {
    var dir: ObjCBool = false
    return path.hasPrefix("/") && URL(fileURLWithPath: path).lastPathComponent == tool
      && fm.fileExists(atPath: path, isDirectory: &dir) && !dir.boolValue
      && fm.isExecutableFile(atPath: path)
  }
  if let explicit = UserDefaults.standard.string(forKey: "cli." + tool) {
    guard valid(explicit) else { throw ProbeError.missing }
    return explicit
  }
  var dirs =
    brewDirs
    + [".local/bin", ".volta/bin", ".npm-global/bin", ".bun/bin", "bin"].map {
      home.appendingPathComponent($0).path
    }
  let nvm = home.appendingPathComponent(".nvm/versions/node")
  let versions = (try? fm.contentsOfDirectory(atPath: nvm.path)) ?? []
  for v in versions.sorted(by: { $0.compare($1, options: .numeric) == .orderedDescending })
  where v.hasPrefix("v") {
    dirs.append(nvm.appendingPathComponent(v + "/bin").path)
  }
  let name = tool == "codex" ? "Codex" : "Claude"
  for base in ["/Applications", home.appendingPathComponent("Applications").path] {
    dirs.append(base + "/" + name + ".app/Contents/Resources")
  }
  for dir in dirs {
    let path = dir + "/" + tool
    if valid(path) { return path }
  }
  throw ProbeError.missing
}
func loginState(_ path: String, _ i: Int) -> String {
  let p = makeProcess(path, i == 0 ? ["login", "status"] : ["auth", "status", "--json"], home)
  p.standardInput = FileHandle.nullDevice
  let result = Pipe()
  p.standardOutput = i == 0 ? FileHandle.nullDevice : result
  do { try p.run() } catch { return NSLocalizedString("Avvio non riuscito", comment: "") }
  let deadline = Date().addingTimeInterval(8)
  while p.isRunning && Date() < deadline { Thread.sleep(forTimeInterval: 0.1) }
  if p.isRunning {
    p.terminate()
    return NSLocalizedString("Verifica scaduta", comment: "")
  }
  guard p.terminationStatus == 0 else {
    return NSLocalizedString("Accesso non confermato", comment: "")
  }
  if i == 1 {
    let info = json(result.fileHandleForReading.readDataToEndOfFile())
    guard info["loggedIn"] as? Bool == true else {
      return NSLocalizedString("Accesso non confermato", comment: "")
    }
  }
  return NSLocalizedString("Accesso verificato", comment: "")
}
func makeProcess(_ path: String, _ args: [String], _ dir: URL) -> Process {
  let p = Process()
  p.executableURL = URL(fileURLWithPath: path)
  p.arguments = args
  p.currentDirectoryURL = dir
  var env = ProcessInfo.processInfo.environment
  env["PATH"] =
    ([
      URL(fileURLWithPath: path).deletingLastPathComponent().path,
      home.appendingPathComponent(".local/bin").path,
    ] + brewDirs).joined(separator: ":") + ":/usr/bin:/bin:/usr/sbin:/sbin"
  p.environment = env
  p.standardError = FileHandle.nullDevice
  return p
}
func rpc() throws -> [Quota] {
  let p = makeProcess(
    try cliPath("codex"), ["-s", "read-only", "-a", "never", "app-server"], support)
  let input = Pipe()
  let output = Pipe()
  p.standardInput = input
  p.standardOutput = output
  try p.run()
  let writer = input.fileHandleForWriting
  let reader = output.fileHandleForReading
  defer {
    try? writer.close()
    try? reader.close()
    if p.isRunning { p.terminate() }
  }
  var buf = Data()
  let end = Date().addingTimeInterval(16)
  func request(_ id: Int, _ method: String, _ args: J) throws -> J {
    var d = try JSONSerialization.data(
      withJSONObject: ["id": id, "method": method, "params": args] as J)
    d.append(10)
    try writer.write(contentsOf: d)
    while Date() < end {
      if let idx = buf.firstIndex(of: 10) {
        let j = json(Data(buf[..<idx]))
        buf.removeSubrange(...idx)
        if j["id"] as? Int != id { continue }
        guard let r = j["result"] as? J else { throw ProbeError.invalid }
        return r
      }
      var fd = pollfd(fd: reader.fileDescriptor, events: Int16(POLLIN), revents: 0)
      if poll(&fd, 1, 500) == 0 { continue }
      let bytes = reader.availableData
      guard !bytes.isEmpty, buf.count < 4_194_304 else { throw ProbeError.invalid }
      buf.append(bytes)
    }
    throw ProbeError.timeout
  }
  _ = try request(
    1, "initialize", ["clientInfo": ["name": "tokenbar", "title": "TokenBar", "version": "2.0"]])
  let result = try request(2, "account/rateLimits/read", [:])
  guard let r = (result["rateLimitsByLimitId"] as? J)?["codex"] as? J ?? result["rateLimits"] as? J,
    (r["limitId"] as? String ?? "codex") == "codex"
  else { throw ProbeError.invalid }
  let rows: [Quota] = ["primary", "secondary"].compactMap { key in
    guard let row = r[key] as? J, let pct = row["usedPercent"] as? Double, (0...100).contains(pct),
      let minutes = row["windowDurationMins"] as? Int, minutes > 0,
      let end = row["resetsAt"] as? Double, end > Date().timeIntervalSince1970
    else { return nil }
    return Quota(
      source: "Codex RPC", minutes: minutes, used: pct, reset: Date(timeIntervalSince1970: end),
      seen: Date())
  }
  guard !rows.isEmpty else { throw ProbeError.invalid }
  return rows
}
func claude() throws -> [Quota] {
  let reader = Reader()
  let start = Date()
  guard let script = Bundle.main.path(forResource: "usage", ofType: "exp"),
    let projects = reader.config()["projects"] as? [String: J],
    let dir = projects.keys.filter({ path in
      path.hasPrefix(home.path + "/") && projects[path]?["hasTrustDialogAccepted"] as? Bool == true
        && FileManager.default.fileExists(atPath: path)
        && !FileManager.default.fileExists(atPath: path + "/.claude")
    }).sorted(by: { a, b in
      let x = a.contains("/scratch-")
      let y = b.contains("/scratch-")
      return x == y ? a < b : x
    }).first
  else { throw ProbeError.missing }
  let cli = try cliPath("claude")
  let p = makeProcess("/usr/bin/expect", [script, cli], URL(fileURLWithPath: dir))
  let oldPath = p.environment?["PATH"] ?? "/usr/bin:/bin"
  p.environment?["PATH"] =
    URL(fileURLWithPath: cli).deletingLastPathComponent().path + ":" + oldPath
  p.standardOutput = FileHandle.nullDevice
  p.standardInput = FileHandle.nullDevice
  try p.run()
  p.waitUntilExit()
  reader.loadClaude()
  let rows = reader.state.meters[1].active.filter {
    $0.seen >= start.addingTimeInterval(p.terminationStatus == 0 ? -90 : 0)
  }
  guard !rows.isEmpty else { throw ProbeError.invalid }
  return rows
}
