import AppKit
import SwiftUI

final class PanelState: ObservableObject {
  @Published var presented = false
  @Published var pinned = false
  @Published var unlocked = false
  @Published var compact = false
  @Published var arrow: CGFloat = 192.5
  var action: (String) -> Void = { _ in }
}

private struct Bubble: Shape {
  let tip: CGFloat
  let pointer: Bool
  func path(in rect: CGRect) -> Path {
    let top: CGFloat = pointer ? 10 : 0
    let x = min(rect.width - 34, max(34, tip))
    let right = rect.maxX
    let bottom = rect.maxY
    let r: CGFloat = 20
    var p = Path()
    p.move(to: CGPoint(x: r, y: top))
    if pointer {
      p.addLine(to: CGPoint(x: x - 14, y: top))
      p.addCurve(
        to: CGPoint(x: x, y: 0.6), control1: CGPoint(x: x - 9, y: top),
        control2: CGPoint(x: x - 4, y: 0.6))
      p.addCurve(
        to: CGPoint(x: x + 14, y: top), control1: CGPoint(x: x + 4, y: 0.6),
        control2: CGPoint(x: x + 9, y: top))
    }
    p.addArc(
      tangent1End: CGPoint(x: right, y: top), tangent2End: CGPoint(x: right, y: bottom), radius: r)
    p.addArc(
      tangent1End: CGPoint(x: right, y: bottom), tangent2End: CGPoint(x: 0, y: bottom), radius: r)
    p.addArc(tangent1End: CGPoint(x: 0, y: bottom), tangent2End: CGPoint(x: 0, y: top), radius: r)
    p.addArc(tangent1End: CGPoint(x: 0, y: top), tangent2End: CGPoint(x: right, y: top), radius: r)
    p.closeSubpath()
    return p
  }
}
private struct Handle: NSViewRepresentable {
  final class Grip: NSView {
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) {
      if window?.isMovable == true { window?.performDrag(with: event) }
    }
  }
  func makeNSView(context: Context) -> Grip { Grip() }
  func updateNSView(_ view: Grip, context: Context) {}
}
struct Chrome<Body: View>: View {
  @ObservedObject var state: PanelState
  let title: String, icon: String
  let busy: Bool, refresh: () -> Void
  @ViewBuilder let content: () -> Body
  func control(_ glyph: String, _ label: String, _ op: String) -> some View {
    Button {
      state.action(op)
    } label: {
      Image(systemName: glyph).frame(width: 19, height: 22).contentShape(Rectangle())
    }.buttonStyle(.plain).help(label).accessibilityLabel(label)
  }
  var body: some View {
    let mask = Bubble(tip: state.arrow, pointer: !state.unlocked)
    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 8) {
        Image(systemName: icon).foregroundStyle(brand)
        Text(title).font(.title2.bold())
        if state.unlocked {
          Handle().frame(maxWidth: .infinity).frame(height: 22).overlay(
            Image(systemName: "arrow.up.and.down.and.arrow.left.and.right").foregroundStyle(
              .secondary
            ).allowsHitTesting(false)
          ).help(NSLocalizedString("Trascina per spostare", comment: ""))
        } else {
          Spacer()
        }
        Button(action: refresh) {
          ZStack {
            if busy {
              ProgressView().controlSize(.small)
            } else {
              Image(systemName: "arrow.clockwise")
            }
          }.frame(width: 19, height: 22)
        }.buttonStyle(.plain).disabled(busy).help(NSLocalizedString("Aggiorna", comment: ""))
          .accessibilityLabel(NSLocalizedString("Aggiorna", comment: ""))
        control(
          state.unlocked ? "lock.open" : "lock",
          state.unlocked
            ? NSLocalizedString("Riancora", comment: "")
            : NSLocalizedString("Sblocca lo spostamento", comment: ""), "lock")
        control(
          state.pinned ? "pin.fill" : "pin",
          state.pinned
            ? NSLocalizedString("Chiudi al clic esterno", comment: "")
            : NSLocalizedString("Tieni in primo piano", comment: ""), "pin")
        control(
          state.compact ? "rectangle.expand.vertical" : "rectangle.compress.vertical",
          state.compact
            ? NSLocalizedString("Espandi", comment: "") : NSLocalizedString("Riduci", comment: ""),
          "compact")
        control("xmark", NSLocalizedString("Nascondi", comment: ""), "hide")
      }
      content()
    }.padding(16).frame(width: 385).monospacedDigit().tint(brand)
      .padding(.top, state.unlocked ? 0 : 10)
      .background(.regularMaterial, in: mask)
      .overlay(mask.stroke(.primary.opacity(0.16), lineWidth: 1).allowsHitTesting(false))
      .onGeometryChange(for: CGFloat.self) {
        $0.size.height
      } action: { _ in
        state.action("size")
      }
  }
}

private final class FloatingPanel: NSPanel {
  override var canBecomeKey: Bool { true }
  var dismiss: (() -> Void)?
  override func cancelOperation(_ sender: Any?) { dismiss?() }
}
final class PanelHost: NSObject {
  let state = PanelState()
  private let panel = FloatingPanel(
    contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
    defer: false)
  private weak var button: NSStatusBarButton?
  private var monitor: Any?
  private var compare = false
  var keepOpen: () -> Bool = { false }
  private var makeContent: (() -> NSView)?
  var willShow: () -> Void = {}
  var visible: Bool { panel.isVisible }
  func configure<V: View>(_ button: NSStatusBarButton, _ root: V) {
    self.button = button
    panel.isFloatingPanel = true
    panel.level = .floating
    panel.isMovableByWindowBackground = false
    panel.isMovable = false
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.hidesOnDeactivate = false
    panel.isReleasedWhenClosed = false
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    panel.dismiss = { [weak self] in self?.hide() }
    makeContent = { NSHostingView(rootView: root) }
    pressure.setEventHandler { [weak self] in
      guard let self else { return }
      self.constrained = !self.pressure.data.intersection([.warning, .critical]).isEmpty
      if self.constrained { self.shedHiddenContent() }
    }
    pressure.resume()
    state.action = { [weak self] op in self?.handle(op) }
    NotificationCenter.default.addObserver(
      self, selector: #selector(reanchor),
      name: NSApplication.didChangeScreenParametersNotification, object: nil)
    if let window = button.window {
      NotificationCenter.default.addObserver(
        self, selector: #selector(reanchor), name: NSWindow.didMoveNotification, object: window)
    }
    if CommandLine.arguments.contains("--compare") {
      state.pinned = true
      compare = true
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.show() }
    }
  }
  @objc func reanchor() { if visible && !state.unlocked { position() } }
  func position() {
    guard let host = panel.contentView,
      let screen = (state.unlocked ? panel.screen : button?.window?.screen) ?? NSScreen.main
    else { return }
    let size = host.fittingSize
    let safe = screen.visibleFrame.insetBy(dx: 8, dy: 0)
    let center = button?.window?.frame.midX ?? safe.midX
    var left = state.unlocked ? panel.frame.minX : center - size.width / 2
    if !state.unlocked && compare && safe.width > 790 {
      let first = Bundle.main.bundleIdentifier?.hasSuffix("AltoBar") == true
      let pairLeft = safe.maxX - 782
      left = first ? pairLeft : pairLeft + 397
    }
    left = max(safe.minX, min(left, safe.maxX - size.width))
    let top =
      state.unlocked ? min(safe.maxY, max(safe.minY + size.height, panel.frame.maxY)) : safe.maxY
    let tip = min(size.width - 34, max(34, center - left))
    if state.arrow != tip { state.arrow = tip }
    let frame = NSRect(
      x: round(left), y: round(top - ceil(size.height)), width: size.width,
      height: ceil(size.height))
    if panel.frame != frame { panel.setFrame(frame, display: true) }
    panel.invalidateShadow()
  }
  private let pressure = DispatchSource.makeMemoryPressureSource(
    eventMask: [.normal, .warning, .critical], queue: .main)
  private var constrained = false
  private func shedHiddenContent() {
    guard !visible, mounted, !keepOpen() else { return }
    panel.contentView = nil
    mounted = false
    DispatchQueue.main.async { releaseIdleMemory() }
  }
  private var mounted = false
  func show() {
    state.presented = true
    if !mounted, let makeContent {
      panel.contentView = makeContent()
      mounted = true
    }
    willShow()
    state.unlocked = false
    panel.isMovable = false
    position()
    panel.makeKeyAndOrderFront(nil)
    if monitor == nil {
      monitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) {
        [weak self] _ in
        if let self, !self.state.pinned && !self.keepOpen() { self.hide() }
      }
    }
  }
  func hide() {
    panel.orderOut(nil)
    state.presented = false
    if constrained { DispatchQueue.main.async { [weak self] in self?.shedHiddenContent() } }
    if let monitor {
      NSEvent.removeMonitor(monitor)
      self.monitor = nil
    }
    if compare {
      compare = false
      state.pinned = false
    }
  }
  func handle(_ op: String) {
    switch op {
    case "hide":
      hide()
      return
    case "lock":
      state.unlocked.toggle()
      panel.isMovable = state.unlocked
      compare = false
    case "pin": state.pinned.toggle()
    case "compact": state.compact.toggle()
    default: break
    }
    DispatchQueue.main.async { if self.visible { self.position() } }
  }
}

let brand = Color(
  nsColor: NSColor(name: nil) { appearance in
    if appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua {
      return NSColor(red: 1.0, green: 0.3961, blue: 0.4118, alpha: 1)
    }
    return NSColor(red: 0.7137, green: 0.1451, blue: 0.2039, alpha: 1)
  })
let selectionFill = Color(red: 0.7725, green: 0.1608, blue: 0.2157)
struct BarTabs: View {
  @Binding var selection: Int
  let labels = [
    NSLocalizedString("Sistema", comment: ""), NSLocalizedString("Energia", comment: ""),
    NSLocalizedString("Impostazioni", comment: ""),
  ]
  let values = [0, 1, 2]
  var body: some View {
    HStack(spacing: 0) {
      ForEach(labels.indices, id: \.self) { i in
        let active = selection == values[i]
        Button {
          selection = values[i]
        } label: {
          Text(labels[i]).font(.system(size: 13, weight: active ? .semibold : .medium))
            .lineLimit(1).minimumScaleFactor(0.78).frame(maxWidth: .infinity).frame(height: 25)
            .foregroundStyle(active ? Color.white : Color.primary)
            .background(active ? selectionFill : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
      }
    }.frame(maxWidth: 350).background(.primary.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
  }
}
