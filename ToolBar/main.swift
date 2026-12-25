import SwiftUI

final class Delegate: NSObject, NSApplicationDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let m = Shelf(), pop = PanelHost()
  let target = Target(frame: .zero)
  func applicationDidFinishLaunching(_ n: Notification) {
    MenuStyle.prepare(
      item,
      fallback: UserDefaults.standard.object(forKey: "showCount") as? Bool == false
        ? .icon : .medium)
    NotificationCenter.default.addObserver(
      self, selector: #selector(updateAppearance), name: .menuStyleChanged, object: nil)
    guard let b = item.button else { return }
    UserDefaults.standard.register(defaults: ["openOnDrag": true])
    b.target = self
    b.action = #selector(toggle)
    draw()
    pop.configure(b, Panel(m: m, state: pop.state))
    pop.onPaste { [weak self] in
      guard let self, !self.m.dialog else { return }
      self.m.paste(.general)
      if self.m.tab == 1 { self.pop.state.compact = false }
    }
    m.changed = { [weak self] in self?.draw() }
    m.show = { [weak self] in if let self, !self.pop.visible { self.pop.show() } }
    pop.keepOpen = { [weak self] in self?.m.dialog == true }
    target.frame = b.bounds
    target.autoresizingMask = [.width, .height]
    target.clicked = { [weak self] in self?.toggle() }
    target.hover = { [weak self] flag in
      guard let self else { return }
      self.m.hover = flag
      if flag, UserDefaults.standard.bool(forKey: "openOnDrag") {
        self.m.tab = 0
        self.m.show()
      }
    }
    target.dropped = { [weak self] urls in
      self?.m.add(urls)
      self?.m.show()
    }
    b.addSubview(target)
    Suite.shared.blocked = { [weak self] in self?.m.busy == true }
    Suite.shared.launch { [weak self] in self?.pop.show() }
    draw()
  }
  func draw() {
    guard let b = item.button else { return }
    let face = MenuFace.tool(m.files.count, selection: m.selection.count, busy: m.busy)
    face.apply(b)
    b.toolTip = "ToolBar · " + face.full
    b.setAccessibilityLabel(b.toolTip!)
  }
  @objc func updateAppearance() { self.draw() }
  @objc func toggle() { if pop.visible { pop.hide() } else { pop.show() } }
  func applicationWillTerminate(_ note: Notification) { m.clearPastedImages() }
  func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
    if m.busy {
      m.message = NSLocalizedString("Attendi la fine dell’esportazione", comment: "")
      return .terminateCancel
    }
    return .terminateNow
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
