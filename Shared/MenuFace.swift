import SwiftUI

// Keep the existing StatBar and NetBar preference values.
enum MenuStyle: Int, CaseIterable {
  case extended = 1
  case medium = 0
  case icon = 2
  static var current: Self {
    Self(rawValue: UserDefaults.standard.integer(forKey: "style")) ?? .medium
  }
  static func prepare(_ item: NSStatusItem, fallback: Self) {
    item.autosaveName = NSStatusItem.AutosaveName("Primary")
    UserDefaults.standard.register(defaults: ["style": fallback.rawValue])
  }
}

struct MenuStylePicker: View {
  @AppStorage("style") var style = 0
  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Picker(NSLocalizedString("Aspetto nella barra", comment: ""), selection: $style) {
        Text(NSLocalizedString("Estesa", comment: "")).tag(1)
        Text(NSLocalizedString("Media", comment: "")).tag(0)
        Text(NSLocalizedString("Solo icona", comment: "")).tag(2)
      }.pickerStyle(.segmented).labelsHidden()
      Text(NSLocalizedString("Tieni premuto ⌘ e trascina l’icona per spostarla.", comment: ""))
        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }.onChange(of: style) { _, _ in
      NotificationCenter.default.post(name: .menuStyleChanged, object: nil)
    }
  }
}

extension Notification.Name {
  static let menuStyleChanged = Notification.Name("menuStyleChanged")
}

// Menu images are 22 pt tall. AppKit adds 8 pt of spacing on each side.
private enum StatusGlyph {
  static func wave(_ ink: NSColor, template: Bool) -> NSImage {
    let image = NSImage(size: NSSize(width: 20, height: 22), flipped: false) { _ in
      ink.setFill()
      for (index, height) in [6, 12, 18, 12, 6].enumerated() {
        let rect = NSRect(
          x: 0.5 + CGFloat(index) * 4, y: 11 - CGFloat(height) / 2, width: 3,
          height: CGFloat(height))
        NSBezierPath(roundedRect: rect, xRadius: 1.5, yRadius: 1.5).fill()
      }
      return true
    }
    image.isTemplate = template
    return image
  }
  static func arrows() -> NSImage {
    let image = NSImage(size: NSSize(width: 20, height: 22), flipped: false) { _ in
      NSColor.black.setStroke()
      let p = NSBezierPath()
      p.lineWidth = 2.5
      p.lineJoinStyle = .round
      p.lineCapStyle = .round
      for (x, direction) in [(CGFloat(5.5), CGFloat(1)), (14.5, -1)] {
        let tip = 11 + direction * 7.5
        p.move(to: CGPoint(x: x, y: 11 - direction * 7))
        p.line(to: CGPoint(x: x, y: tip))
        p.move(to: CGPoint(x: x - 3.5, y: tip - direction * 3.5))
        p.line(to: CGPoint(x: x, y: tip))
        p.line(to: CGPoint(x: x + 3.5, y: tip - direction * 3.5))
      }
      p.stroke()
      return true
    }
    image.isTemplate = true
    return image
  }
}

private func networkReadout(_ rows: [String]) -> NSImage {
  // Fixed columns keep arrows, right-aligned digits and units anchored even across unit changes.
  let image = NSImage(size: NSSize(width: 72, height: 22), flipped: false) { _ in
    let font = NSFont.monospacedDigitSystemFont(ofSize: 9.5, weight: .semibold)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
    func draw(_ string: String, _ x: CGFloat, _ center: CGFloat, _ right: Bool = false) {
      let text = string as NSString
      let size = text.size(withAttributes: attrs)
      let origin = CGPoint(
        x: right ? x - ceil(size.width * 2) / 2 : x, y: round(2 * center - size.height) / 2)
      text.draw(at: origin, withAttributes: attrs)
    }
    if rows.count == 1 {
      draw(rows[0], 14, 11)
    } else {
      for (i, row) in rows.enumerated() {
        let fields = row.split(separator: " ")
        guard fields.count == 3 else { continue }
        let center: CGFloat = i == 0 ? 16.25 : 5.75
        draw(String(fields[0]), 3, center)
        draw(String(fields[1]), 39, center, true)
        draw(String(fields[2]), 42, center)
      }
    }
    return true
  }
  image.isTemplate = true
  return image
}

struct MenuFace {
  let symbol: String
  var full: String
  var short: [String]
  static func token(_ entries: [(String, String)]) -> Self {
    let labels = entries.map { $0.0 + " " + $0.1 }
    return Self(symbol: "chart.bar.fill", full: labels.joined(separator: "   "), short: labels)
  }
  static func net(_ down: String, _ up: String, online: Bool = true) -> Self {
    let rows = online ? ["↓ " + down, "↑ " + up] : [NSLocalizedString("Offline", comment: "")]
    return Self(
      symbol: online ? "arrow.up.arrow.down" : "wifi.slash", full: rows.joined(separator: "   "),
      short: rows)
  }
  static func clip(_ count: Int, _ files: Int, paused: Bool) -> Self {
    let status =
      paused
      ? NSLocalizedString("In pausa", comment: "")
      : String(count)
        + (count == 1
          ? NSLocalizedString(" appunto", comment: "") : NSLocalizedString(" appunti", comment: ""))
    return Self(
      symbol: paused ? "clipboard" : "doc.on.clipboard",
      full: status + " · " + String(files)
        + (files == 1
          ? NSLocalizedString(" file singolo", comment: "")
          : NSLocalizedString(" file", comment: "")),
      short: [paused ? NSLocalizedString("Pausa", comment: "") : String(count)])
  }
  static func tool(_ files: Int, selection: Int, busy: Bool) -> Self {
    let suffix =
      selection > 0
      ? " · " + String(selection)
        + (selection == 1
          ? NSLocalizedString(" selezionato", comment: "")
          : NSLocalizedString(" selezionati", comment: "")) : ""
    return Self(
      symbol: "wrench.and.screwdriver.fill",
      full: busy
        ? NSLocalizedString("Esporto…", comment: "")
        : files == 0
          ? NSLocalizedString("Pronta", comment: "")
          : String(files)
            + (files == 1
              ? NSLocalizedString(" file singolo", comment: "")
              : NSLocalizedString(" file", comment: "")) + suffix,
      short: [busy ? "…" : String(files)])
  }
  func image(_ style: MenuStyle) -> NSImage {
    if symbol == "arrow.up.arrow.down" || symbol == "wifi.slash" {
      if style == .medium { return networkReadout(short) }
      if style == .icon && symbol == "arrow.up.arrow.down" { return StatusGlyph.arrows() }
    }
    let rows: [String] =
      style == .icon ? [] : style == .medium ? short : (full.isEmpty ? [] : [full])
    let two = rows.count == 2
    let font = NSFont.monospacedDigitSystemFont(ofSize: two ? 9.5 : 12, weight: .semibold)
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
    let width = rows.map { ($0 as NSString).size(withAttributes: attrs).width }.max() ?? 0
    let showMark = rows.isEmpty || symbol != "arrow.up.arrow.down"
    let inset: CGFloat = showMark ? 23 : 1
    let size = NSSize(width: rows.isEmpty ? 20 : inset + 1 + ceil(width), height: 22)
    let result = NSImage(size: size, flipped: false) { bounds in
      if showMark,
        let mark = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?
          .withSymbolConfiguration(.init(pointSize: 14, weight: .medium))
      {
        let scale = min(18 / mark.size.width, 18 / mark.size.height)
        let w = round(mark.size.width * scale)
        let h = round(mark.size.height * scale)
        mark.draw(in: NSRect(x: 10 - w / 2, y: 11 - h / 2, width: w, height: h))
      }
      for (i, label) in rows.enumerated() {
        let text = label as NSString
        let center: CGFloat = two ? (i == 0 ? 16.25 : 5.75) : 11
        let y = round(2 * center - text.size(withAttributes: attrs).height) / 2
        text.draw(at: CGPoint(x: inset, y: y), withAttributes: attrs)
      }
      return true
    }
    result.isTemplate = true
    return result
  }
  func apply(_ b: NSStatusBarButton) {
    b.imagePosition = .imageOnly
    b.image = image(.current)
  }
}

func statImage(
  _ selected: [Int], _ values: [String], _ symbols: [String], _ style: Int, _ colors: Bool,
  _ colorInk: NSColor
) -> NSImage {
  if style == 2 || selected.isEmpty {
    return StatusGlyph.wave(colors ? colorInk : .black, template: !colors)
  }
  let w: CGFloat =
    selected.reduce(CGFloat.zero) { a, i in
      a + (style == 0 ? (i == 2 || i == 5 ? 40 : 34) : (i == 2 || i == 5 ? 55 : 53))
    }
  let image = NSImage(size: NSSize(width: w, height: 22))
  image.lockFocus()
  var x: CGFloat = 0
  func text(
    _ s: String, _ size: CGFloat, _ bold: NSFont.Weight, _ color: NSColor, _ center: CGFloat,
    _ y: CGFloat
  ) {
    let attr: [NSAttributedString.Key: Any] = [
      .font: NSFont.monospacedDigitSystemFont(ofSize: size, weight: bold), .foregroundColor: color,
    ]
    let str = s as NSString
    str.draw(
      at: NSPoint(x: round((center - str.size(withAttributes: attr).width / 2) * 2) / 2, y: y),
      withAttributes: attr)
  }
  func icon(_ symbol: String, _ x: CGFloat, _ width: CGFloat, _ color: NSColor) {
    guard let mark = NSImage(systemSymbolName: symbol, accessibilityDescription: nil) else {
      return
    }
    let rect = NSRect(x: x, y: (22 - width) / 2, width: width, height: width)
    mark.draw(in: rect)
    color.setFill()
    rect.fill(using: .sourceAtop)
  }
  for i in selected {
    let width: CGFloat =
      style == 0 ? (i == 2 || i == 5 ? 40 : 34) : (i == 2 || i == 5 ? 55 : 53)
    let color: NSColor = colors ? colorInk : .black
    if style == 0 {
      text(["CPU", "RAM", "RPM", "TEMP", "BAT", "WATT"][i], 8, .bold, color, x + width / 2, 12)
      text(values[i], 11, .semibold, colors ? .white : .black, x + width / 2, -0.5)
    } else {
      icon(symbols[i], x + 1, 14, color)
      text(values[i], 11, .semibold, colors ? .white : .black, x + (width + 14) / 2, 4.5)
    }
    x += width
  }
  image.unlockFocus()
  image.isTemplate = !colors
  return image
}
