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
            grid, with: .color(.white.opacity(0.10)),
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
struct Tile: View {
  var i: Int
  @ObservedObject var model: StateModel
  @State var hover = false
  var body: some View {
    let active = model.screen == 0 && model.selected == i
    Button {
      model.selected = i
      model.action("detail")
    } label: {
      VStack(alignment: .leading, spacing: 6) {
        HStack(spacing: 5) {
          Image(systemName: symbols[i])
          Text(["CPU", "RAM", "RPM", "TEMP"][i]).font(.system(size: 10, weight: .bold)).tracking(
            0.7)
        }.foregroundStyle(hues[i])
        Text(model.live.value(i)).font(.system(size: 23, weight: .semibold, design: .rounded))
          .minimumScaleFactor(0.7).lineLimit(1)
        Spark(samples: model.history, i: i).frame(height: 24)
      }.padding(11).frame(maxWidth: .infinity, alignment: .leading)
        .background(
          RoundedRectangle(cornerRadius: 15).fill(
            hues[i].opacity(active ? 0.15 : hover ? 0.12 : 0.055))
        )
        .overlay(
          RoundedRectangle(cornerRadius: 15).stroke(
            hues[i].opacity(active ? 0.72 : hover ? 0.42 : 0.13), lineWidth: 1)
        )
        .contentShape(Rectangle())
    }.buttonStyle(.plain).onHover { hover = $0 }.help(
      ["Processore", "Memoria", "Ventola", "Temperature"][i])
  }
}
struct Details: View {
  @ObservedObject var model: StateModel
  var i: Int { model.selected }
  var r: Reading { model.live }
  func gb(_ d: Double) -> String { number(d, 2) + " GB" }
  var data: [(String, String)] {
    switch i {
    case 0: return [("Processore", chipName.isEmpty ? "Apple Silicon":chipName), ("Core", "\(r.cores.count)"), ("Media 60 s", avg)]
    case 1: return [("In uso", gb(r.used)), ("Compressa", gb(r.compressed)), ("Swap", gb(r.swap))]
    case 2:
      return [("Stato", r.fanText), ("Massimo", number(r.limit) + " rpm"), ("Media 60 s", avg)]
    default:
      return [
        ("Core più caldo", degrees(r.hot)), ("GPU", degrees(r.gpu)), ("Batteria", degrees(r.batt)),
      ]
    }
  }
  var avg: String {
    let v = model.history.map { $0.values[i] }.filter { $0.isFinite }
    return v.isEmpty ? "—" : number(v.reduce(0, +) / Double(v.count), 1) + (i == 0 ? "%" : " rpm")
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 11) {
      HStack {
        Text(["Carico CPU", "Memoria unificata", "Velocità ventola", "Temperatura CPU"][i]).font(
          .system(size: 15, weight: .semibold))
        Spacer()
        Text(
          [
            "\(r.cores.count) core", number(totalRAM) + " GB · " + r.pressureText, "Giri al minuto",
            "Media dei sensori",
          ][i]
        ).font(.caption).foregroundStyle(.secondary)
      }
      Spark(samples: model.history, i: i, large: true).frame(height: 73)
      HStack {
        Text("−60 s")
        Spacer()
        Text("−30 s")
        Spacer()
        Text("Ora")
      }.foregroundStyle(.secondary).font(.system(size: 10))
      HStack(spacing: 4) {
        ForEach(0..<3, id: \.self) { k in
          VStack(alignment: .leading, spacing: 3) {
            Text(data[k].0).font(.caption).foregroundStyle(.secondary)
            Text(data[k].1).font(.system(size: 14, weight: .semibold, design: .rounded)).lineLimit(
              1
            ).minimumScaleFactor(0.75)
          }.frame(maxWidth: .infinity, alignment: .leading)
        }
      }
      if i == 0 {
        HStack(spacing: 5) {
          ForEach(r.cores.indices, id: \.self) { k in
            GeometryReader { g in
              ZStack(alignment: .leading) {
                Capsule().fill(.white.opacity(0.12))
                Capsule().fill(hues[0]).frame(width: g.size.width * r.cores[k] / 100)
              }
            }.frame(height: 5).help("Core \(k+1) · " + number(r.cores[k]) + "%")
          }
        }.frame(height: 14)
      } else if i == 2 {
        FanControls(fan: model.fan, r: r)
      } else {
        Text(
          [
            "", "Memoria cablata  " + gb(r.wired), "",
            "Sensore Wi-Fi  " + degrees(r.wifi),
          ][i]
        ).font(.caption).foregroundStyle(.secondary).frame(height: 14)
      }
    }.padding(.horizontal, 4)
  }
}
struct Options: View {
  @ObservedObject var model: StateModel
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text("Nella barra dei menu").font(.headline)
      HStack {
        ForEach(0..<4, id: \.self) { i in
          Toggle(labels[i], isOn: Binding(get: { model.visible[i] }, set: { _ in model.change(i) }))
          if i != 3 { Spacer() }
        }
      }
      Picker("Aspetto", selection: $model.style) {
        Text("Compatto").tag(0)
        Text("Icone").tag(1)
        Text("Solo logo").tag(2)
      }.pickerStyle(.segmented).onChange(of: model.style) { _, v in
        defaults.set(v, forKey: "style")
        model.action("draw")
      }
      Picker("Aggiorna ogni", selection: $model.interval) {
        ForEach([1, 2, 5], id: \.self) { n in Text("\(n) s").tag(n) }
      }.pickerStyle(.segmented).onChange(of: model.interval) { _, v in
        defaults.set(v, forKey: "interval")
        model.action("timer")
      }
      HStack {
        Toggle("Colori", isOn: $model.colors).onChange(of: model.colors) { _, v in
          defaults.set(v, forKey: "color")
          model.action("draw")
        }
        Spacer()
        Toggle(
          "Avvia al login",
          isOn: Binding(get: { model.login }, set: { model.action($0 ? "login" : "logout") }))
      }.toggleStyle(.switch).controlSize(.small)
      if !model.error.isEmpty { Text(model.error).font(.caption).foregroundStyle(.orange) }
    }
  }
}
struct DragZone: NSViewRepresentable {
  final class Handle: NSView {
    override var mouseDownCanMoveWindow: Bool { false }
    override func mouseDown(with event: NSEvent) {
      guard let window, window.isMovable else { return }
      window.performDrag(with: event)
    }
  }
  func makeNSView(context: Context) -> Handle { Handle() }
  func updateNSView(_ view: Handle, context: Context) {}
}
struct HeaderButton: View {
  let icon: String, tip: String, action: () -> Void
  @State var hover = false
  var body: some View {
    Button(action: action) {
      Image(systemName: icon).font(.system(size: 13, weight: .medium)).frame(width: 26, height: 26)
        .background(.white.opacity(hover ? 0.14 : 0.045), in: Circle()).contentShape(Circle())
    }.buttonStyle(.plain).help(tip).onHover { hover = $0 }
  }
}
struct Panel: View {
  @ObservedObject var model: StateModel
  var body: some View {
    VStack(alignment: .leading, spacing: 15) {
      HStack(spacing: 7) {
        Image(systemName: "waveform.path.ecg").font(.system(size: 19, weight: .semibold))
          .foregroundStyle(hues[0])
        Text("AltoBar").font(.system(size: 18, weight: .bold, design: .rounded))
        Text(chipName.replacingOccurrences(of:"Apple ",with:"")).font(.system(size: 10, weight: .bold)).padding(.horizontal, 6).padding(
          .vertical, 3
        ).background(.white.opacity(0.10), in: Capsule()).foregroundStyle(.secondary)
        if model.unlocked {
          DragZone().frame(maxWidth: .infinity).frame(height: 26)
            .overlay(
              Image(systemName: "arrow.up.and.down.and.arrow.left.and.right").foregroundStyle(
                .secondary
              ).allowsHitTesting(false)
            )
            .help("Trascina qui per spostare il pannello")
        } else {
          Spacer()
        }
        HeaderButton(
          icon: model.unlocked ? "lock.open.fill" : "lock.fill",
          tip: model.unlocked ? "Blocca sotto la barra dei menu" : "Sblocca lo spostamento"
        ) { model.action("lock") }
        HeaderButton(
          icon: model.pinned ? "pin.fill" : "pin",
          tip: model.pinned ? "Chiudi al clic esterno" : "Tieni aperto al clic esterno"
        ) { model.action("pin") }
        HeaderButton(
          icon: model.screen == 1 ? "rectangle.expand.vertical" : "rectangle.compress.vertical",
          tip: "Riduci o espandi"
        ) { model.action("compact") }
        HeaderButton(
          icon: model.screen == 2 ? "chevron.backward" : "slider.horizontal.3", tip: "Personalizza"
        ) { model.action("settings") }
        HeaderButton(icon: "xmark", tip: "Nascondi") { model.action("hide") }
      }
      if model.screen == 2 {
        Options(model: model)
      } else {
        HStack(spacing: 8) { ForEach(0..<4, id: \.self) { i in Tile(i: i, model: model) } }
        if model.screen == 0 { Details(model: model) }
      }
      if model.screen != 1 {
        Divider()
        HStack {
          Button {
            model.action("monitor")
          } label: {
            Label("Monitoraggio Attività", systemImage: "arrow.up.right.square")
          }
          Spacer()
          Text(model.interval == 1 ? "Ogni secondo" : "Ogni \(model.interval) s").foregroundStyle(
            .secondary)
          Divider().frame(height: 11)
          Button("Esci") { NSApp.terminate(nil) }
        }.buttonStyle(.plain).font(.caption)
      }
    }.padding(18).frame(width: 454).monospacedDigit()
      .background(
        LinearGradient(
          colors: [
            Color(red: 0.10, green: 0.13, blue: 0.18), Color(red: 0.065, green: 0.073, blue: 0.105),
          ], startPoint: .topLeading, endPoint: .bottomTrailing)
      )
      .clipShape(RoundedRectangle(cornerRadius: 22))
      .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.14), lineWidth: 1))
      .environment(\.colorScheme, .dark).foregroundStyle(.white)
  }
}
