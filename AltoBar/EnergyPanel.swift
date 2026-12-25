import SwiftUI

struct EnergyPanel: View {
  @ObservedObject var m: Power
  @ObservedObject var state: PanelState
  @AppStorage("display") var mode = 0
  var v: Charge { m.live }
  func stat(_ key: String, _ val: String) -> some View {
    HStack {
      Text(key).foregroundStyle(.secondary)
      Spacer()
      Text(val).fontWeight(.medium)
    }
  }
  var headline: some View {
    HStack(spacing: 16) {
      ZStack {
        Circle().stroke(brand.opacity(0.16), lineWidth: 6)
        Circle().trim(from: 0, to: CGFloat(v.level ?? 0) / 100).stroke(
          brand, style: StrokeStyle(lineWidth: 6, lineCap: .round)
        ).rotationEffect(.degrees(-90))
        Text(v.level.map { "\($0)%" } ?? "—").font(
          .system(size: state.compact ? 14 : 18, weight: .bold, design: .rounded))
      }.frame(width: state.compact ? 53 : 72, height: state.compact ? 53 : 72).padding(4)
      VStack(alignment: .leading, spacing: 5) {
        HStack {
          Image(systemName: v.external ? "powerplug.fill" : "battery.75percent").foregroundStyle(
            brand)
          Text(v.state).font(.headline)
        }
        Text(v.estimate).font(.callout).foregroundStyle(.secondary)
        if let w = v.watts {
          Text(v.loadLabel + "  " + decimal(w) + " W").font(.caption.weight(.medium))
            .foregroundStyle(brand)
        }
      }
    }.frame(maxWidth: .infinity, alignment: .leading).card()
  }
  var chart: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Text(v.loadLabel).font(.headline)
        Spacer()
        if !m.points.isEmpty {
          Text(
            NSLocalizedString("Picco  ", comment: "") + decimal(m.points.map { $0.1 }.max() ?? 0)
              + " W"
          ).font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      Canvas { g, size in
        let base = size.height - 3
        let peak = max(1, m.points.map { $0.1 }.max() ?? 1)
        for i in 0...3 {
          let y = base * CGFloat(i) / 3 + 1
          var grid = Path()
          grid.move(to: CGPoint(x: 0, y: y))
          grid.addLine(to: CGPoint(x: size.width, y: y))
          g.stroke(
            grid, with: .color(.primary.opacity(0.12)),
            style: StrokeStyle(lineWidth: 0.65, dash: [2, 3]))
        }
        var p = Path()
        for (i, pair) in m.points.enumerated() {
          let pt = CGPoint(
            x: (size.width - 3) * max(0, 1 - m.now.timeIntervalSince(pair.0) / 300),
            y: base - (base - 3) * pair.1 / peak)
          if i == 0 || pair.0.timeIntervalSince(m.points[i - 1].0) > 14 {
            p.move(to: pt)
          } else {
            p.addLine(to: pt)
          }
        }
        g.stroke(p, with: .color(brand), style: StrokeStyle(lineWidth: 1.9, lineJoin: .round))
        if let pt = p.currentPoint {
          g.fill(
            Path(ellipseIn: CGRect(x: pt.x - 3, y: pt.y - 3, width: 6, height: 6)),
            with: .color(brand))
        }
      }.frame(height: 60)
      HStack {
        Text(NSLocalizedString("5 min fa", comment: ""))
        Spacer()
        Text(NSLocalizedString("Ora", comment: ""))
      }.foregroundStyle(.secondary).font(.caption2)
    }.frame(maxWidth: .infinity, alignment: .leading).card()
  }
  var energy: some View {
    VStack(alignment: .leading, spacing: 11) {
      if v.watts != nil { chart }
      VStack(spacing: 9) {
        stat(
          NSLocalizedString("Alimentazione", comment: ""),
          v.external
            ? NSLocalizedString("Alimentatore", comment: "")
            : NSLocalizedString("Batteria", comment: ""))
        if let w = v.adapter { stat(NSLocalizedString("Potenza nominale", comment: ""), "\(w) W") }
        if let b = v.battery {
          stat(
            NSLocalizedString("Flusso batteria", comment: ""),
            (b > 0 ? "+" : "") + decimal(b) + " W")
        }
        if let t = v.temperature {
          stat(NSLocalizedString("Temperatura batteria", comment: ""), decimal(t) + " °C")
        }
      }.frame(maxWidth: .infinity, alignment: .leading).card()
    }
  }
  var health: some View {
    VStack(alignment: .leading, spacing: 12) {
      Text(NSLocalizedString("SALUTE DELLA BATTERIA", comment: "")).font(.caption2.bold()).tracking(
        1
      ).foregroundStyle(.secondary)
      VStack(spacing: 10) {
        stat(NSLocalizedString("Capacità massima", comment: ""), m.health.maximum ?? "—")
        stat(NSLocalizedString("Condizione", comment: ""), m.health.condition ?? "—")
        stat(NSLocalizedString("Cicli di carica", comment: ""), v.cycles.map(String.init) ?? "—")
        if let voltage = v.voltage {
          stat(NSLocalizedString("Tensione", comment: ""), decimal(voltage, 2) + " V")
        }
        stat(
          NSLocalizedString("Risparmio energetico", comment: ""),
          ProcessInfo.processInfo.isLowPowerModeEnabled
            ? NSLocalizedString("Attivo", comment: "")
            : NSLocalizedString("Disattivato", comment: ""))
      }.frame(maxWidth: .infinity, alignment: .leading).card()
      Button(NSLocalizedString("Apri impostazioni Batteria", comment: "")) {
        NSWorkspace.shared.open(
          URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!)
      }
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      headline
      if v.level != nil {
        Picker(NSLocalizedString("Dettaglio", comment: ""), selection: $m.tab) {
          Text(NSLocalizedString("Consumi", comment: "")).tag(0)
          Text(NSLocalizedString("Salute batteria", comment: "")).tag(1)
        }.labelsHidden().pickerStyle(.segmented)
        if m.tab == 0 { energy } else { health }
      } else if v.watts != nil {
        chart
      } else {
        Text(NSLocalizedString("Questo Mac non segnala una batteria interna.", comment: ""))
          .foregroundStyle(.secondary)
      }
    }
  }
}
