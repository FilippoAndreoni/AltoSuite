import AppKit
import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let m = NetModel(), pop = PanelHost()
  var last = ""
  func applicationDidFinishLaunching(_ note: Notification) {
    MenuStyle.prepare(item, fallback: .medium)
    NotificationCenter.default.addObserver(
      self, selector: #selector(updateAppearance), name: .menuStyleChanged, object: nil)
    guard let b = item.button else { return }
    b.target = self
    b.action = #selector(toggle)
    pop.configure(b, Panel(m: m, state: pop.state))

    m.panelOpen = { [weak self] in self?.pop.visible == true }
    pop.willShow = { [weak self] in self?.m.objectWillChange.send() }
    m.isVisible = { [weak self] in self?.pop.visible == true && self?.pop.state.compact == false }
    m.onChange = { [weak self] in self?.draw() }
    Suite.shared.launch { [weak self] in self?.pop.show() }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(sleep), name: NSWorkspace.willSleepNotification, object: nil)
    m.start()
    draw()
    let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.m.tick() }
    timer.tolerance = 0.075
    RunLoop.main.add(timer, forMode: .common)
  }
  @objc func sleep() {
    m.save()
    m.meter = Meter()
    m.samples = []
    m.resetScan()
    m.external = nil
    m.speed = nil
    m.ping = nil
  }
  func applicationWillTerminate(_ n: Notification) {
    m.monitor.cancel()
    if FileManager.default.fileExists(atPath: Bundle.main.bundlePath) { m.save() }
  }
  @objc func updateAppearance() { self.draw() }
  @objc func toggle() {
    if pop.visible {
      pop.hide()
      m.apps = []
      return
    }
    pop.show()
    m.details()
    if m.live { m.scanApps() }
  }
  func draw() {
    guard let b = item.button else { return }
    let prefs = UserDefaults.standard
    let bits = prefs.bool(forKey: "bits")
    let style = prefs.integer(forKey: "style")
    let incoming = amount(m.rate.down, rate: true, bits: bits)
    let outgoing = amount(m.rate.up, rate: true, bits: bits)
    let down = "↓ " + incoming
    let up = "↑ " + outgoing
    let key = "\(style)" + m.id + m.link + down + up
    if key == last { return }
    let needsImage = MenuStyle.current != .icon || !last.hasPrefix("\(style)" + m.id + m.link)
    last = key
    b.toolTip = "NetBar · " + m.link + "    " + down + "    " + up
    b.setAccessibilityLabel(b.toolTip!)
    guard needsImage else { return }
    MenuFace.net(
      incoming, outgoing,
      online: !m.id.isEmpty
    ).apply(b)
  }
}
let app = NSApplication.shared
if let id = Bundle.main.bundleIdentifier,
  NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: {
    $0.processIdentifier != ProcessInfo.processInfo.processIdentifier
  })
{
  exit(0)
}
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
