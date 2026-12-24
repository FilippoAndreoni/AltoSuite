import AppKit
import SwiftUI

func menuImage(_ m: StateModel) -> NSImage {
  let selected = m.visible.indices.filter { m.visible[$0] }
  return statImage(
    selected, (0..<6).map { m.menuValue($0) }, symbols, m.style, m.colors, NSColor(hues[0]))
}

extension StateModel {
  func menuValue(_ i: Int) -> String {
    if i == 4 { return power.live.level.map { String($0) + "%" } ?? "—" }
    if i == 5 { return power.live.watts.map { String(Int($0.rounded())) + " W" } ?? "—" }
    return live.value(i)
  }
}
