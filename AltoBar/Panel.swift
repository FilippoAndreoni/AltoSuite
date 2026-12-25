import AppKit
import SwiftUI

struct Spark: View {
  let samples: [Reading], i: Int
  var large = false
  var body: some View {
    Canvas { ctx, size in
      let w = size.width
      let h = size.height
      let valid = samples.filter { $0.values[i].isFinite }
      let cap = i == 2 ? max(1000, samples.last?.limit ?? 7200) : 100
      let color = hues[i]
      if large {
        for k in 0...3 {
          var grid = Path()
          let y = 2 + (h - 4) * Double(k) / 3
          grid.move(to: CGPoint(x: 0, y: y))
          grid.addLine(to: CGPoint(x: w, y: y))
          ctx.stroke(
            grid, with: .color(.primary.opacity(0.10)),
            style: StrokeStyle(lineWidth: 0.7, dash: [3, 4]))
        }
      }
      guard let last = samples.last, !valid.isEmpty else { return }
      var line = Path()
      var first: CGPoint?
      var end: CGPoint?
      for s in valid {
        let x = w * max(0, 1 - last.time.timeIntervalSince(s.time) / 60)
        let y = h - 3 - (h - 6) * min(1, max(0, s.values[i] / cap))
        let pt = CGPoint(x: x, y: y)
        if first == nil {
          first = pt
          line.move(to: pt)
        } else {
          line.addLine(to: pt)
        }
        end = pt
      }
      guard let a = first, let b = end else { return }
      var area = line
      area.addLine(to: CGPoint(x: b.x, y: h))
      area.addLine(to: CGPoint(x: a.x, y: h))
      area.closeSubpath()
      ctx.fill(
        area,
        with: .linearGradient(
          Gradient(colors: [color.opacity(0.32), color.opacity(0.02)]),
          startPoint: CGPoint(x: 0, y: 0), endPoint: CGPoint(x: 0, y: h)))
      ctx.stroke(
        line, with: .color(color),
        style: StrokeStyle(lineWidth: large ? 2 : 1.4, lineCap: .round, lineJoin: .round))
      ctx.fill(
        Path(ellipseIn: CGRect(x: b.x - 2.5, y: b.y - 2.5, width: 5, height: 5)),
        with: .color(color))
    }
  }
}
struct Options: View {
  @ObservedObject var model: StateModel
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(NSLocalizedString("Nella barra dei menu", comment: "")).font(.headline)
      LazyVGrid(
        columns: Array(repeating: GridItem(.flexible(), alignment: .leading), count: 3), spacing: 10
      ) {
        ForEach(0..<6, id: \.self) { i in
          Toggle(labels[i], isOn: Binding(get: { model.visible[i] }, set: { _ in model.change(i) }))

        }
      }
      MenuStylePicker()
      HStack {
        Toggle(NSLocalizedString("Colori", comment: ""), isOn: $model.colors).onChange(
          of: model.colors
        ) { _, v in
          defaults.set(v, forKey: "color")
          model.action("draw")
        }
      }.toggleStyle(.switch).controlSize(.small)
      AppPreferences()
    }
  }
}
struct Heading: View {
  let i: Int
  var body: some View {
    HStack(spacing: 7) {
      Image(systemName: symbols[i]).foregroundStyle(hues[i])
      Text(["CPU", "RAM", NSLocalizedString("Ventola", comment: ""), "Temperature"][i]).font(
        .headline)
    }
  }
}
extension View {
  func card() -> some View {
    padding(14).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 15))
  }
}
struct MetricCard: View {
  let presented: Bool
  @AppStorage("cpuRanking") private var cpuRanking = false
  @AppStorage("ramRanking") private var ramRanking = false
  var ranking: Bool { i == 0 ? cpuRanking : i == 1 && ramRanking }
  @ObservedObject var model: StateModel
  let i: Int
  var r: Reading { model.live }
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Heading(i: i)
        Spacer()
        if i < 2 {
          Text(i == 0 ? processorTitle : number(r.used, 1) + " / " + number(totalRAM) + " GB").font(
            .caption
          ).foregroundStyle(.secondary).lineLimit(1).minimumScaleFactor(0.8)
          Spacer(minLength: 0)
          Picker(
            NSLocalizedString("Dettaglio", comment: ""),
            selection: i == 0 ? $cpuRanking : $ramRanking
          ) {
            Text(NSLocalizedString("Grafico", comment: "")).tag(false)
            Text("App").tag(true)
          }.labelsHidden().pickerStyle(.segmented).controlSize(.small).frame(width: 128)
        } else {
          Text(r.fanText).foregroundStyle(.secondary).font(.caption)
        }
      }
      if ranking {
        if presented { ResourceList(memory: i == 1) } else { Color.clear.frame(height: 106) }
      } else {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
          Text(r.value(i)).font(.system(size: 20, weight: .semibold, design: .rounded))
          Text(
            i == 0
              ? NSLocalizedString("in uso", comment: "")
              : i == 1 ? NSLocalizedString("in uso", comment: "") : "rpm"
          ).foregroundStyle(.secondary)
          Spacer()
          Text(
            i == 0 ? degrees(r.temp) : i == 1 ? r.pressureText : "Max " + number(r.limit) + " rpm"
          )
          .foregroundStyle(.secondary).font(.caption)
        }
        if i < 2 {
          GeometryReader { g in
            ZStack(alignment: .leading) {
              Capsule().fill(hues[i].opacity(0.15))
              Capsule().fill(hues[i]).frame(
                width: g.size.width * (r.values[i].isFinite ? max(0, min(1, r.values[i] / 100)) : 0)
              )
            }
          }.frame(height: 6)
        }
        Spark(samples: model.history, i: i, large: true).frame(height: i == 2 ? 42 : 62)
        if i == 0 {
          HStack(spacing: 4) {
            Text(String(format: NSLocalizedString("%@ core", comment: ""), "\(r.cores.count)"))
              .font(.caption2).foregroundStyle(.secondary)
            ForEach(r.cores.indices, id: \.self) { k in
              GeometryReader { g in
                ZStack(alignment: .leading) {
                  Capsule().fill(hues[0].opacity(0.14))
                  Capsule().fill(hues[0]).frame(width: g.size.width * r.cores[k] / 100)
                }
              }.frame(height: 4).help(
                String(format: NSLocalizedString("Core %@ · ", comment: ""), "\(k+1)")
                  + number(r.cores[k]) + "%")
            }
          }
        } else if i == 1 {
          HStack {
            Text(NSLocalizedString("Cablata ", comment: "") + number(r.wired, 1) + " GB")
            Spacer()
            Text(NSLocalizedString("Compressa ", comment: "") + number(r.compressed, 1) + " GB")
            Spacer()
            Text(NSLocalizedString("Swap ", comment: "") + number(r.swap, 1) + " GB")
          }.font(.caption2).foregroundStyle(.secondary).help(
            NSLocalizedString("Cablata ", comment: "") + number(r.wired, 1) + " GB")
        } else {
          FanControls(fan: model.fan, r: r)
        }
      }
    }.card()
  }
}
struct DashboardTile: View {
  @ObservedObject var model: StateModel
  @ObservedObject var state: PanelState
  let i: Int
  @State private var hovered = false
  var body: some View {
    let selected = model.selected == i && !state.compact
    let tint = hues[i]
    Button {
      model.selected = i
      model.screen = 0
      state.compact = false
    } label: {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 4) {
          Image(systemName: symbols[i]).foregroundStyle(tint)
          Text(["CPU", "RAM", "RPM", "TEMP"][i]).font(.system(size: 10, weight: .semibold))
        }
        Text(model.live.value(i)).font(.system(size: 19, weight: .semibold, design: .rounded))
          .lineLimit(1).minimumScaleFactor(0.75)
        Spark(samples: model.history, i: i).frame(height: 22)
      }.padding(9).frame(maxWidth: .infinity, alignment: .leading)
        .background(
          selected ? tint.opacity(0.13) : Color.primary.opacity(hovered ? 0.1 : 0.05),
          in: RoundedRectangle(cornerRadius: 13)
        )
        .overlay(
          RoundedRectangle(cornerRadius: 13).stroke(
            selected ? tint.opacity(0.75) : .clear, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }.buttonStyle(.plain).onHover { hovered = $0 }.help(labels[i])
  }
}
struct Panel: View {
  @ObservedObject var model: StateModel
  @ObservedObject var state: PanelState
  var r: Reading { model.live }
  var body: some View {
    Chrome(
      state: state, title: "StatBar", icon: "waveform.path.ecg", busy: false,
      refresh: { model.action("refresh") }
    ) {
      if !state.compact {
        BarTabs(selection: $model.screen)
      }
      if !state.compact && model.screen == 1 {
        EnergyPanel(m: model.power, state: state)
      } else if !state.compact && model.screen == 2 {
        Options(model: model)
        Divider()
        Button(NSLocalizedString("Apri Monitoraggio Attività", comment: "")) {
          model.action("monitor")
        }
      } else {
        if !state.compact {
          Text(NSLocalizedString("ULTIMI 60 SECONDI", comment: "")).font(.caption2.bold()).tracking(
            1
          ).foregroundStyle(.secondary)
        }
        HStack(spacing: 8) {
          ForEach(0..<4, id: \.self) { i in DashboardTile(model: model, state: state, i: i) }
        }
        if !state.compact {
          if model.selected < 3 {
            MetricCard(presented: state.presented, model: model, i: model.selected)
          } else {
            VStack(alignment: .leading, spacing: 9) {
              HStack {
                Heading(i: 3)
                Spacer()
                Text(sensorTitle).foregroundStyle(.secondary).font(.caption)
              }
              HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text(degrees(r.temp)).font(.system(size: 20, weight: .semibold, design: .rounded))
                Text("CPU").foregroundStyle(.secondary)
                Spacer()
                Text(hotTitle + "  " + degrees(r.hot)).font(.caption).foregroundStyle(.secondary)
              }
              Spark(samples: model.history, i: 3, large: true).frame(height: 62)
              HStack {
                Text("GPU  " + degrees(r.gpu))
                Spacer()
                Text(NSLocalizedString("Batteria  ", comment: "") + degrees(r.batt))
                Spacer()
                Text("Wi-Fi  " + degrees(r.wifi))
              }.font(.caption2).foregroundStyle(.secondary)
            }.card()
          }
        }
      }
      if !state.compact {
        Divider()
        HStack {
          Text(
            NSLocalizedString("Lettura locale · ", comment: "")
              + r.time.formatted(date: .omitted, time: .shortened)
          )
          .foregroundStyle(.secondary)
          Spacer()
          SuiteButton()
          Button(NSLocalizedString("Esci", comment: "")) { NSApp.terminate(nil) }.buttonStyle(
            .plain)
        }.font(.caption)
      }
    }
  }
}
