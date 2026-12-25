import AppKit
import ServiceManagement
import SwiftUI
import UserNotifications

final class Delegate: NSObject, NSApplicationDelegate, UNUserNotificationCenterDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let pop = PanelHost(), model = Model(), reader = Reader()
  let queue = DispatchQueue(label: "local.tokenbar.read", qos: .utility)
  var busy = false, local = Snapshot()
  var direct = [[Quota](), [Quota]()]
  var last = [Date.distantPast, Date.distantPast], activity = [Date.distantPast, Date.distantPast],
    failures = [0, 0]
  let defaults = UserDefaults.standard
  func applicationDidFinishLaunching(_ notification: Notification) {
    Suite.shared.launch { [weak self] in self?.pop.show() }
    MenuStyle.prepare(item, fallback: .extended)
    NotificationCenter.default.addObserver(
      self, selector: #selector(updateAppearance), name: .menuStyleChanged, object: nil)
    guard let b = item.button else { return }

    reader.changes.start(reader.roots, queue: queue)
    try? FileManager.default.createDirectory(at: support, withIntermediateDirectories: true)
    defaults.register(defaults: ["auto": false])
    UNUserNotificationCenter.current().delegate = self
    model.action = { [weak self] op in self?.action(op) }
    drawMenu(model.snapshot)
    b.target = self
    b.action = #selector(toggle)
    b.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
    pop.willShow = { [weak self] in self?.model.objectWillChange.send() }
    pop.configure(
      b,
      Panel(
        model: model, state: pop.state,
        refresh: { [weak self] in
          self?.update(force: true)
          self?.query(true)
        }))
    update()
    query(false)
    Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
      self.update()
      self.query(false)
    }
    Timer.scheduledTimer(withTimeInterval: 900, repeats: true) { _ in self.model.fetch() }
  }
  func userNotificationCenter(
    _ center: UNUserNotificationCenter, willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) { completionHandler([.banner, .list]) }
  func action(_ op: String) {
    model.notice = ""
    switch op {
    case "alerts":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { ok, _ in
        DispatchQueue.main.async {
          self.defaults.set(ok, forKey: "alerts")
          if !ok {
            self.model.notice =
              NSLocalizedString(
                "Consenti gli avvisi in Impostazioni di Sistema → Notifiche → TokenBar.",
                comment: "")
          }
          self.publish()
        }
      }
    case "silent": defaults.set(false, forKey: "alerts")
    default: break
    }
  }
  var lastMenu = ""
  func drawMenu(_ s: Snapshot) {
    guard let b = item.button else { return }
    let key = "\(MenuStyle.current.rawValue):" + s.menuTitle
    guard key != lastMenu else { return }
    lastMenu = key
    s.menuFace.apply(b)
    b.setAccessibilityLabel("TokenBar " + s.menuTitle)
  }
  @objc func updateAppearance() { self.drawMenu(self.model.snapshot) }
  @objc func toggle() {
    if pop.visible {
      pop.hide()
      return
    }
    update(force: true)
    pop.show()
    query(false)
  }
  func query(_ force: Bool) {
    guard force || defaults.bool(forKey: "auto") else { return }
    for i in 0..<2 {
      guard (try? cliPath(i == 0 ? "codex" : "claude")) != nil else {
        model.messages[i] = ""
        continue
      }
      let active = pop.visible || Date().timeIntervalSince(activity[i]) < 600
      let interval: Double =
        failures[i] > 0
        ? min(900, 150 * pow(2, Double(failures[i]))) : active ? (i == 0 ? 120 : 300) : 900
      let expired = (direct[i] + Array(local.meters[i].limits.values)).contains {
        $0.reset <= Date() && $0.reset > last[i]
      }
      guard !model.loading[i],
        force || Date().timeIntervalSince(last[i]) >= (expired ? 15 : interval)
      else { continue }
      model.loading[i] = true
      last[i] = Date()
      DispatchQueue.global(qos: .utility).async {
        let rows = try? (i == 0 ? rpc() : claude())
        DispatchQueue.main.async {
          self.model.loading[i] = false
          if let rows {
            self.direct[i] = rows
            self.failures[i] = 0
            self.model.messages[i] = ""
          } else {
            self.failures[i] += 1
            self.model.messages[i] =
              i == 0
              ? NSLocalizedString("Codex RPC non disponibile · lettura locale", comment: "")
              : NSLocalizedString("Nessuna nuova quota da /usage · lettura locale", comment: "")
          }
          self.publish()
        }
      }
    }
  }
  func update(force: Bool = false) {
    if busy { return }
    busy = true
    queue.async {
      let s = autoreleasepool { self.reader.scan(force: force) }
      DispatchQueue.main.async {
        for i in 0..<2 where s.meters[i].today.total > self.local.meters[i].today.total {
          self.activity[i] = Date()
        }
        if self.failures[1] > 0, s.meters[1].active.contains(where: { $0.seen > self.last[1] }) {
          self.failures[1] = 0
          self.model.messages[1] = ""
        }
        self.local = s
        self.busy = false
        self.publish()
      }
    }
  }
  func publish() {
    var s = local
    var changed = false
    for i in 0..<2 {
      if i == 0, let newest = direct[i].first?.seen {
        s.meters[i].limits = s.meters[i].limits.filter { $0.value.seen > newest }
      }
      for q in direct[i] { s.meters[i].record(q) }
      for q in s.meters[i].active {
        if model.history.add(i, q) { changed = true }
        notify(i, q)
      }
    }
    if changed { model.history.save() }
    if pop.visible { model.objectWillChange.send() }
    model.snapshot = s
    let title = s.menuTitle
    drawMenu(s)
    let detail = s.meters.flatMap {
      $0.active.map { $0.source + " " + $0.label + " " + $0.percent + " " + clock($0.seen) }
    }.joined(separator: " · ")
    let info =
      title + " " + detail + " rpc=" + (direct[0].first.map { clock($0.seen) } ?? "—")
      + " login=\(Suite.shared.login) " + model.messages.joined(separator: " ")
    let file = support.appendingPathComponent("menu.txt")
    if (try? String(contentsOf: file, encoding: .utf8)) != info {
      try? info.write(to: file, atomically: true, encoding: .utf8)
    }
    item.button?.toolTip =
      s.providers.isEmpty
      ? s.emptyText
      : s.providers.map { i in
        let m = s.meters[i]
        let text =
          m.active.isEmpty
          ? compact(m.today.total) + NSLocalizedString(" token oggi", comment: "")
          : m.active.map { $0.label + " " + $0.percent + " (" + clock($0.seen) + ")" }.joined(
            separator: ", ")
        return brands[i] + " · " + text
      }.joined(separator: "\n")
  }
}
let app = NSApplication.shared
if NSRunningApplication.runningApplications(
  withBundleIdentifier: Bundle.main.bundleIdentifier ?? "local.macbars.beta.TokenBar"
)
.contains(where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }) {
  exit(0)
}
let delegate = Delegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
