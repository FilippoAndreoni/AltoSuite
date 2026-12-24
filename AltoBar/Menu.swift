import AppKit
import SwiftUI

func menuImage(_ m: StateModel) -> NSImage {
  let selected = m.visible.indices.filter { m.visible[$0] }
  let logo = m.style == 2 || selected.isEmpty
  let w: CGFloat =
    logo
    ? 24
    : selected.reduce(CGFloat.zero) { a, i in
      a + (m.style == 0 ? (i == 2 ? 40 : 34) : (i == 2 ? 55 : 53))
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
  if logo {
    icon("waveform.path.ecg", 2, 20, m.colors ? NSColor(hues[0]) : .black)
  } else {
    for i in selected {
      let width: CGFloat = m.style == 0 ? (i == 2 ? 40 : 34) : (i == 2 ? 55 : 53)
      let color: NSColor = m.colors ? NSColor(hues[i]) : .black
      if m.style == 0 {
        text(["CPU", "RAM", "RPM", "TEMP"][i], 8, .bold, color, x + width / 2, 12)
        text(m.live.value(i), 11, .semibold, m.colors ? .white : .black, x + width / 2, -0.5)
      } else {
        icon(symbols[i], x + 1, 14, color)
        text(m.live.value(i), 11, .semibold, m.colors ? .white : .black, x + (width + 14) / 2, 4.5)
      }
      x += width
    }
  }
  image.unlockFocus()
  image.isTemplate = !m.colors
  return image
}
