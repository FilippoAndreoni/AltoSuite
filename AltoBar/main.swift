import AppKit
import ServiceManagement
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let m = StateModel()
  let sampler = Sampler()
  let queue = DispatchQueue(label: "local.altobar.samples", qos: .utility)
  let popup = PanelHost()
  var timer: Timer?
  var reading = false
  var outside: Any?
  var previous: String?
  var initial = true
  func applicationDidFinishLaunching(_ note: Notification) {
    Suite.shared.blocked = { [weak self] in self?.m.fan.busy == true }
    Suite.shared.launch { [weak self] in self?.popup.show() }
    guard let b = item.button else { return }
    b.target = self
    b.action = #selector(toggle)
    b.setAccessibilityLabel("StatBar")
    popup.configure(b, Panel(model: m, state: popup.state))
    popup.keepOpen = { [weak self] in self?.m.fan.busy == true }
    m.action = { [weak self] op in self?.action(op) }
    m.login = SMAppService.mainApp.status == .enabled
    if CommandLine.arguments.contains("--fan") { m.selected = 2 }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
    draw()
    schedule()
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
    if CommandLine.arguments.contains("--show") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { self.popup.show() }
    }
  }
  @objc func sleeping() { m.fan.stop() }
  func applicationWillTerminate(_ note: Notification) { m.fan.stop() }
  @objc func wake() {
    initial = true
    m.history.removeAll()
    tick()
  }
  func schedule() {
    timer?.invalidate()
    let seconds = TimeInterval([1, 2, 5].contains(m.interval) ? m.interval : 2)
    timer = Timer.scheduledTimer(withTimeInterval: seconds, repeats: true) { [weak self] _ in
      self?.tick()
    }
    timer?.tolerance = seconds * 0.1
    tick()
  }
  func tick() {
    if reading { return }
    reading = true
    let warm = initial
    initial = false
    queue.async {
      if warm {
        _ = self.sampler.read()
        Thread.sleep(forTimeInterval: 0.35)
      }
      let sample = self.sampler.read()
      DispatchQueue.main.async {
        self.m.push(sample)
        self.reading = false
        self.draw()
      }
    }
  }
  func draw() {
    let v = m.live
    let key = (0..<4).map { v.value($0) }.joined(separator: " ")
    guard previous != key else { return }
    previous = key
    item.button?.image = menuImage(m)
    item.button?.toolTip =
      "StatBar   ·   CPU " + v.value(0) + "   RAM " + v.value(1) + "   Ventola " + v.value(2)
      + " rpm   CPU " + degrees(v.temp)
  }
  @objc func toggle() {
    if popup.visible {
      popup.hide()
    } else {
      m.login = SMAppService.mainApp.status == .enabled
      popup.show()
    }
  }
  func action(_ op: String) {
    switch op {
    case "refresh": tick()
    case "timer": schedule()
    case "draw":
      previous = nil
      draw()
    case "login", "logout":
      m.error = ""
      do {
        if op == "login" {
          try SMAppService.mainApp.register()
        } else {
          try SMAppService.mainApp.unregister()
        }
      } catch { m.error = "Controlla gli elementi di login in Impostazioni di Sistema." }
      m.login = SMAppService.mainApp.status == .enabled
      if SMAppService.mainApp.status == .requiresApproval {
        m.error = "Autorizza StatBar in Elementi login."
      }
    case "monitor":
      NSWorkspace.shared.open(
        URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
      if !popup.state.pinned { popup.hide() }
      return
    default: break
    }

  }
}
defaults.register(defaults: ["interval": 1])
let app = NSApplication.shared
if NSRunningApplication.runningApplications(
  withBundleIdentifier: Bundle.main.bundleIdentifier ?? "local.macbars.beta.AltoBar"
)
.contains(
  where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier })
{
  exit(0)
}
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
