import AppKit
import ServiceManagement
import SwiftUI

class FloatingPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { orderOut(nil) }
}
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let m = StateModel()
  let sampler = Sampler()
  let queue = DispatchQueue(label: "local.altobar.samples", qos: .utility)
  let panel = FloatingPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)
  var host: NSHostingView<Panel>!
  var timer: Timer?
  var reading = false
  var outside: Any?
  var previous: String?
  var initial = true
  func applicationDidFinishLaunching(_ note: Notification) {
    guard let b = item.button else { return }
    b.target = self
    b.action = #selector(toggle)
    b.setAccessibilityLabel("AltoBar")
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.isMovableByWindowBackground = false
    panel.isMovable = false
    panel.backgroundColor = .clear
    panel.isOpaque = false
    panel.hasShadow = true
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.delegate = self
    host = NSHostingView(rootView: Panel(model: m))
    panel.contentView = host
    m.action = { [weak self] op in self?.action(op) }
    m.fan.resized = { [weak self] in
      DispatchQueue.main.async { if self?.panel.isVisible == true { self?.position(false) } }
    }
    m.login = SMAppService.mainApp.status == .enabled
    if CommandLine.arguments.contains("--fan") { m.selected = 2 }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(sleeping), name: NSWorkspace.willSleepNotification, object: nil)
    NotificationCenter.default.addObserver(
      self, selector: #selector(reanchor),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    if let statusWindow = b.window {
      NotificationCenter.default.addObserver(
        self, selector: #selector(reanchor), name: NSWindow.didMoveNotification,
        object: statusWindow)
    }
    draw()
    schedule()
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(wake), name: NSWorkspace.didWakeNotification, object: nil)
    if CommandLine.arguments.contains("--show") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.85) { self.show() }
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
      "AltoBar   ·   CPU " + v.value(0) + "   RAM " + v.value(1) + "   Ventola " + v.value(2)
      + " rpm   CPU " + degrees(v.temp)
  }
  @objc func reanchor() {
    if panel.isVisible && !m.unlocked { position(true) }
  }
  func position(_ force: Bool) {
    let anchor = force || !m.unlocked
    let screen = (anchor ? item.button?.window?.screen : panel.screen) ?? NSScreen.main!
    let safe = screen.visibleFrame.insetBy(dx: 8, dy: 0)
    let size = host.fittingSize
    var left = panel.frame.minX
    var top = panel.frame.maxY
    if anchor {
      let center = item.button?.window?.frame.midX ?? safe.maxX
      left =
        (screen.frame.contains(NSPoint(x: center, y: screen.frame.midY)) ? center : safe.maxX)
        - size.width / 2
      top = safe.maxY
    }
    left = max(safe.minX, min(left, safe.maxX - size.width))
    top = min(safe.maxY, max(safe.minY + size.height, top))
    panel.setFrame(
      NSRect(x: round(left), y: round(top - size.height), width: size.width, height: size.height),
      display: true)
    panel.invalidateShadow()
  }
  func show() {
    m.login = SMAppService.mainApp.status == .enabled
    m.unlocked = false
    panel.isMovable = false
    position(true)
    panel.makeKeyAndOrderFront(nil)
    if outside == nil {
      outside = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
        [weak self] _ in
        if self?.m.pinned == false && self?.m.fan.busy == false { self?.hide() }
      }
    }
  }
  func hide() {
    panel.orderOut(nil)
    if let monitor = outside {
      NSEvent.removeMonitor(monitor)
      outside = nil
    }
  }
  @objc func toggle() { if panel.isVisible { hide() } else { show() } }
  func action(_ op: String) {
    switch op {
    case "hide":
      hide()
      return
    case "detail": m.screen = 0
    case "compact": m.screen = m.screen == 1 ? 0 : 1
    case "settings": m.screen = m.screen == 2 ? 0 : 2
    case "lock":
      m.unlocked.toggle()
      panel.isMovable = m.unlocked
    case "pin": m.pinned.toggle()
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
        m.error = "Autorizza AltoBar in Elementi login."
      }
    case "monitor":
      NSWorkspace.shared.open(
        URL(fileURLWithPath: "/System/Applications/Utilities/Activity Monitor.app"))
      if !m.pinned { hide() }
      return
    default: break
    }
    DispatchQueue.main.async { if self.panel.isVisible { self.position(false) } }
  }
}
defaults.register(defaults: ["interval": 1])
let app = NSApplication.shared
if NSRunningApplication.runningApplications(withBundleIdentifier: "local.macbars.beta.AltoBar").contains(
  where: { $0.processIdentifier != ProcessInfo.processInfo.processIdentifier })
{
  exit(0)
}
let delegate = AppDelegate()
app.setActivationPolicy(.accessory)
app.delegate = delegate
app.run()
