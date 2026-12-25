import ServiceManagement
import SwiftUI

extension View {
  func card(_ inset: CGFloat = 13) -> some View {
    padding(inset).frame(maxWidth: .infinity, alignment: .leading).background(
      .primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 14))
  }
}
struct SpeedTile: View {
  let download: Bool, flow: Flow, history: [Flow], bits: Bool, small: Bool
  var tint: Color {
    download
      ? brand
      : Color(
        nsColor: NSColor(name: nil) { a in
          a.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? .init(red: 0.31, green: 0.84, blue: 0.77, alpha: 1)
            : .init(red: 0.0, green: 0.43, blue: 0.4, alpha: 1)
        })
  }
  var body: some View {
    VStack(alignment: .leading, spacing: small ? 5 : 9) {
      Label(
        download
          ? NSLocalizedString("DOWNLOAD", comment: "") : NSLocalizedString("UPLOAD", comment: ""),
        systemImage: download ? "arrow.down.left" : "arrow.up.right"
      ).font(.caption.bold()).tracking(0.65).foregroundStyle(tint)
      Text(amount(download ? flow.down : flow.up, rate: true, bits: bits)).font(
        .system(size: small ? 17 : 21, weight: .semibold, design: .rounded)
      ).lineLimit(1).minimumScaleFactor(0.7)
      if !small {
        Canvas { ctx, size in
          let numbers = history.map { download ? $0.down : $0.up }
          let peak = max(1024, numbers.max() ?? 0)
          let base = size.height - 2
          for y in [0.0, 0.5, 1.0] {
            var line = Path()
            line.move(to: .init(x: 0, y: base * y + 1))
            line.addLine(to: .init(x: size.width, y: base * y + 1))
            ctx.stroke(
              line, with: .color(.primary.opacity(0.09)),
              style: StrokeStyle(lineWidth: 0.6, dash: [2, 3]))
          }
          guard !numbers.isEmpty else { return }
          var p = Path()
          for (i, n) in numbers.enumerated() {
            let x = CGFloat(60 - numbers.count + i) * size.width / 59
            let point = CGPoint(x: x, y: base - (base - 1) * (n / peak))
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
          }
          let end = p.currentPoint!
          ctx.stroke(
            p, with: .color(tint),
            style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
          p.addLine(to: CGPoint(x: size.width, y: base))
          p.addLine(to: CGPoint(x: CGFloat(60 - numbers.count) * size.width / 59, y: base))
          p.closeSubpath()
          ctx.fill(
            p,
            with: .linearGradient(
              Gradient(colors: [tint.opacity(0.32), tint.opacity(0.01)]), startPoint: .zero,
              endPoint: CGPoint(x: 0, y: base)))
          ctx.fill(
            Path(ellipseIn: CGRect(x: end.x - 3, y: end.y - 2, width: 4, height: 4)),
            with: .color(tint))
        }.frame(height: 40)
      }
    }.card(12)
  }
}
struct Panel: View {
  @ObservedObject var m: NetModel
  @ObservedObject var state: PanelState
  @AppStorage("bits") var bits = false
  @State var speedConfirm = false
  @State var copied = ""
  func section(_ title: String) -> some View {
    Text(title).font(.caption.bold()).tracking(1.2).foregroundStyle(.secondary)
  }
  var tiles: some View {
    HStack(spacing: 9) {
      ForEach([true, false], id: \.self) { d in
        SpeedTile(download: d, flow: m.rate, history: m.samples, bits: bits, small: state.compact)
      }
    }
  }
  func address(_ title: String, _ ip: String?) -> some View {
    HStack {
      Text(title).foregroundStyle(.secondary)
      Spacer()
      if let ip {
        Button {
          let board = NSPasteboard.general
          board.clearContents()
          board.setString(ip, forType: .string)
          copied = title
          DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            if copied == title { copied = "" }
          }
        } label: {
          HStack {
            Text(ip).lineLimit(1).truncationMode(.middle)
            Image(systemName: copied == title ? "checkmark" : "doc.on.doc").foregroundStyle(brand)
          }
        }.help(NSLocalizedString("Copia indirizzo", comment: "")).buttonStyle(.plain)
      } else if title == NSLocalizedString("IP pubblico", comment: "") {
        Button(
          m.busy == "ip"
            ? NSLocalizedString("Ricerca…", comment: "") : NSLocalizedString("Mostra", comment: "")
        ) { m.test("ip") }.buttonStyle(.plain)
          .foregroundStyle(brand).disabled(!m.busy.isEmpty || m.id.isEmpty).help(
            NSLocalizedString("Chiede l’indirizzo a ipify", comment: ""))
      } else {
        Text("—")
      }
    }
  }
  var connection: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Label(
          m.link, systemImage: m.id.isEmpty ? "wifi.slash" : m.link == "Wi-Fi" ? "wifi" : "network"
        ).font(.headline)
        if !m.id.isEmpty { Text(m.id).font(.caption).foregroundStyle(.secondary) }
        Spacer()
        if let signal = m.wifi.db {
          Text("\(signal) dBm").fontWeight(.medium).foregroundStyle(brand)
        }
      }
      if let channel = m.wifi.channel {
        HStack {
          if let band = m.wifi.band { Text(band) }
          Text(String(format: NSLocalizedString("Canale %@", comment: ""), "\(channel)"))
          Spacer()
          if let link = m.wifi.link {
            Text(
              String(format: NSLocalizedString("Link  %@ Mb/s", comment: ""), "\(value(link,0))"))
          }
        }.font(.caption).foregroundStyle(.secondary)
      }
      Divider()
      address(NSLocalizedString("IP locale", comment: ""), m.local)
      address(NSLocalizedString("IP pubblico", comment: ""), m.external)
    }.card()
  }
  var diagnostics: some View {
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Label(m.ping ?? NSLocalizedString("Latenza", comment: ""), systemImage: "waveform.path.ecg")
          .fontWeight(.medium)
        Spacer()
        Button(m.busy == "ping" ? NSLocalizedString("Misuro…", comment: "") : "Ping") {
          m.test("ping")
        }.help(
          NSLocalizedString("Tre richieste a 1.1.1.1", comment: ""))
        Button(
          m.busy == "speed"
            ? NSLocalizedString("In corso…", comment: "")
            : NSLocalizedString("Speed test", comment: "")
        ) { speedConfirm = true }
      }.disabled(!m.busy.isEmpty || m.id.isEmpty)
      if let s = m.speed {
        Text("↓ \(value(s.down)) Mb/s     ↑ \(value(s.up)) Mb/s").font(.callout.weight(.medium))
          .foregroundStyle(brand)
      }
      Text(NSLocalizedString("Ping via Cloudflare · Test di velocità via Apple", comment: "")).font(
        .caption
      ).foregroundStyle(
        .secondary)
    }.card().alert(
      NSLocalizedString("Avviare il test di velocità?", comment: ""), isPresented: $speedConfirm
    ) {
      Button(NSLocalizedString("Annulla", comment: ""), role: .cancel) {}
      Button(NSLocalizedString("Avvia test", comment: "")) { m.test("speed") }
    } message: {
      Text(
        NSLocalizedString(
          "Il test usa networkQuality di Apple e può consumare molti dati. Il traffico verrà incluso nei consumi.",
          comment: "")
      )
    }
  }
  var usage: some View {
    let live = m.period == 0
    let f = live ? m.rate : m.ledger.sum(m.period, now: m.now)
    let rows = !state.presented ? [] : (live ? m.apps : m.history.sum(m.period, now: m.now))
    let format: (Double) -> String = { amount($0, rate: live, bits: live && bits) }
    return VStack(alignment: .leading, spacing: 12) {
      Picker(NSLocalizedString("Periodo", comment: ""), selection: $m.period) {
        Text(NSLocalizedString("Ora", comment: "")).tag(0)
        Text(NSLocalizedString("Oggi", comment: "")).tag(1)
        Text(NSLocalizedString("7 giorni", comment: "")).tag(7)
        Text(NSLocalizedString("30 giorni", comment: "")).tag(30)
      }.pickerStyle(.segmented).labelsHidden()
      VStack(alignment: .leading, spacing: 9) {
        HStack(alignment: .firstTextBaseline) {
          Text(format(f.total)).font(.system(size: 24, weight: .semibold, design: .rounded))
          Text(
            live
              ? NSLocalizedString("in totale", comment: "")
              : NSLocalizedString("totali", comment: "")
          ).foregroundStyle(.secondary)
        }
        GeometryReader { g in
          Capsule().fill(brand.opacity(0.24)).overlay(alignment: .leading) {
            Capsule().fill(brand).frame(width: g.size.width * f.down / max(1, f.total))
          }
        }.frame(height: 7)
        HStack {
          Text("↓ " + format(f.down))
          Spacer()
          Text("↑ " + format(f.up))
        }.font(.callout.weight(.medium))
      }.card()
      section(
        live
          ? NSLocalizedString("APP ATTIVE", comment: "")
          : NSLocalizedString("CONSUMI PER APP", comment: ""))
      ZStack {
        if rows.isEmpty {
          Text(
            m.unavailable
              ? NSLocalizedString("Traffico per app non disponibile", comment: "")
              : live
                ? (m.scanning
                  ? NSLocalizedString("Misurazione…", comment: "")
                  : NSLocalizedString("Nessun traffico rilevato", comment: ""))
                : NSLocalizedString("In attesa dei primi consumi", comment: "")
          ).foregroundStyle(.secondary)
        } else {
          ScrollView {
            LazyVStack(spacing: 5) {
              ForEach(rows) { app in
                HStack(spacing: 5) {
                  ProcessLabel(app: app.id)
                  Spacer(minLength: 0)
                  Text("↓ " + format(app.flow.down)).foregroundStyle(brand)
                  Text("↑ " + format(app.flow.up)).foregroundStyle(.secondary)
                }.font(.callout).lineLimit(1).frame(height: 20)
              }
            }.padding(.trailing, 6)
          }.id(m.period)
        }
      }.frame(height: 120).card()
      Text(
        NSLocalizedString(
          "Totale sulla rete attiva. Le stime per app includono tutte le interfacce e possono differire dal totale.",
          comment: "")
      ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }.onAppear { m.scanApps() }.onChange(of: m.period) { _, _ in
      m.apps = []
      m.scanApps()
    }
  }
  var settings: some View {
    VStack(alignment: .leading, spacing: 12) {
      section(NSLocalizedString("BARRA DEI MENU", comment: ""))
      MenuStylePicker()
      Picker(NSLocalizedString("Velocità", comment: ""), selection: $bits) {
        Text(NSLocalizedString("Byte/s", comment: "")).tag(false)
        Text(NSLocalizedString("Bit/s", comment: "")).tag(true)
      }.pickerStyle(.segmented)
      AppPreferences()
      Divider()
      Text(
        NSLocalizedString(
          "NetBar conserva sul Mac nomi e consumi giornalieri delle app per 30 giorni. Nessun sito o indirizzo IP viene salvato.",
          comment: "")
      ).fixedSize(horizontal: false, vertical: true)
      Text(
        NSLocalizedString(
          "Mostra IP pubblico usa ipify. Ping contatta 1.1.1.1. Il test di Apple può consumare molti dati.",
          comment: "")
      ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }
  }
  var body: some View {
    Chrome(
      state: state, title: "NetBar", icon: "arrow.up.arrow.down", busy: !m.busy.isEmpty,
      refresh: {
        m.details()
        m.scanApps()
        m.note = ""

      }
    ) {
      if state.compact {
        tiles
      } else {
        BarTabs(selection: $m.tab)
        if m.tab == 0 {
          HStack {
            section(NSLocalizedString("ULTIMI 60 SECONDI", comment: ""))
            Spacer()
            Text(
              NSLocalizedString("Oggi  ", comment: "") + amount(m.ledger.sum(1, now: m.now).total)
            ).font(.caption)
              .foregroundStyle(.secondary)
          }
          tiles
          connection
          diagnostics
        } else if m.tab == 1 {
          usage
        } else {
          settings
        }
        if !m.note.isEmpty { Text(m.note).font(.caption).foregroundStyle(.orange) }
        Divider()
        HStack {
          Circle().fill(m.id.isEmpty ? Color.secondary : brand).frame(width: 6, height: 6)
          Text(
            m.id.isEmpty
              ? NSLocalizedString("Offline", comment: "")
              : NSLocalizedString("Lettura locale · ", comment: "")
                + m.now.formatted(date: .omitted, time: .shortened)
          ).foregroundStyle(.secondary)
          Spacer()
          SuiteButton()
          Button(NSLocalizedString("Esci", comment: "")) { NSApp.terminate(nil) }.buttonStyle(
            .plain)
        }.font(.caption)
      }
    }.onChange(of: m.tab) { _, v in if v != 1 { m.apps = [] } }
  }
}
