import AppKit
import SwiftUI

let brands = ["Codex", "Claude Code"]
let ink = [brand, brand]
struct Heading: View {
  var i: Int
  var body: some View {
    HStack(spacing: 7) {
      Image(systemName: i == 0 ? "chevron.left.forwardslash.chevron.right" : "sun.max.fill")
        .foregroundStyle(ink[i])
      Text(brands[i]).font(.headline)
    }
  }
}
struct QuotaCard: View {
  let i: Int, m: Meter, history: History, message: String
  var body: some View {
    VStack(alignment: .leading, spacing: 10) {
      HStack {
        Heading(i: i)
        Spacer()
        Text(compact(m.today.total) + NSLocalizedString(" oggi", comment: "")).foregroundStyle(
          .secondary
        ).font(.caption).help(
          NSLocalizedString("Token locali, cache inclusa", comment: ""))
      }
      if m.active.isEmpty {
        Text(compact(m.week.total) + NSLocalizedString(" token negli ultimi 7 giorni", comment: ""))
          .font(.caption).foregroundStyle(
            .secondary)
      }
      ForEach(m.active, id: \.minutes) { q in
        VStack(alignment: .leading, spacing: 5) {
          HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(q.percent).font(.system(size: 20, weight: .semibold, design: .rounded))
            Text(String(format: NSLocalizedString("su %@", comment: ""), "\(q.label)"))
              .foregroundStyle(.secondary)
            Spacer()
            Text(NSLocalizedString("Rinnovo ", comment: "") + clock(q.reset)).foregroundStyle(
              .secondary
            ).font(.caption)
          }
          GeometryReader { g in
            ZStack(alignment: .leading) {
              Capsule().fill(ink[i].opacity(0.15))
              Capsule().fill(
                q.used >= 90
                  ? Color.red : q.used >= 80 ? Color(red: 0.96, green: 0.34, blue: 0.10) : ink[i]
              ).frame(
                width: g.size.width * q.used / 100)
            }
          }.frame(height: 6)
          Text(history.trend(i, q)).font(.caption).foregroundStyle(.secondary)
        }.help(q.source + " · " + clock(q.seen))
      }
      if let oldest = m.active.min(by: { $0.seen < $1.seen }) {
        HStack(spacing: 5) {
          Circle().fill(oldest.stale ? Color.orange : ink[i]).frame(width: 6, height: 6)
          Text(
            oldest.source + " · " + clock(oldest.seen)
              + (oldest.stale ? NSLocalizedString(" · dato da aggiornare", comment: "") : ""))
        }.font(.caption2).foregroundStyle(.secondary)
      }
      if !message.isEmpty {
        Text(message).font(.caption).foregroundStyle(.orange).fixedSize(
          horizontal: false, vertical: true)
      }
    }.padding(14).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 15))
  }
}
struct ChartCard: View {
  let i: Int, m: Meter, weekly: Bool
  @State var selected: Int?
  var body: some View {
    let cal = Calendar.current
    let days = (0..<7).map {
      cal.date(byAdding: .day, value: $0 - 6, to: cal.startOfDay(for: Date()))!
    }
    let values = weekly ? days.map { m.days[$0] ?? 0 } : (0..<24).map { m.hours[$0] ?? 0 }
    let maxValue = Double(max(values.max() ?? 1, 1))
    let totals = weekly ? m.week : m.today
    VStack(alignment: .leading, spacing: 9) {
      HStack {
        Heading(i: i)
        Spacer()
        Text(compact(totals.total)).font(.system(size: 19, weight: .semibold, design: .rounded))
          .help(String(format: NSLocalizedString("%@ token", comment: ""), "\(totals.total)"))
      }
      GeometryReader { geo in
        HStack(alignment: .bottom, spacing: weekly ? 8 : 3) {
          ForEach(values.indices, id: \.self) { k in
            VStack(spacing: 4) {
              Spacer(minLength: 0)
              RoundedRectangle(cornerRadius: 3).fill(
                ink[i].opacity(values[k] == 0 ? 0.12 : selected == nil || selected == k ? 1 : 0.45)
              )
              .frame(height: max(2, CGFloat(values[k]) / maxValue * (geo.size.height - 20)))
              if weekly {
                Text(String(cal.component(.day, from: days[k]))).font(.caption2).foregroundStyle(
                  .secondary)
              }
            }.frame(maxWidth: .infinity).contentShape(Rectangle()).onHover { on in
              if on { selected = k } else if selected == k { selected = nil }
            }
            .help(String(format: NSLocalizedString("%@ token", comment: ""), "\(values[k])"))
          }
        }
      }.frame(height: weekly ? 87 : 68)
      if !weekly {
        HStack {
          Text("00")
          Spacer()
          Text("06")
          Spacer()
          Text("12")
          Spacer()
          Text("18")
          Spacer()
          Text("23")
        }.font(.caption2).foregroundStyle(.secondary)
      }
      if let k = selected, values.indices.contains(k) {
        Text(
          (weekly
            ? String(
              format: NSLocalizedString("Giorno %@", comment: ""),
              "\(cal.component(.day,from:days[k]))")
            : String(format: NSLocalizedString("Ore %@:00", comment: ""), "\(k)")) + " · "
            + values[k].formatted() + NSLocalizedString(" token", comment: "")
        ).font(.caption.bold())
      } else {
        Text(
          NSLocalizedString("Input  ", comment: "") + compact(totals.input)
            + NSLocalizedString("     Output  ", comment: "") + compact(totals.output)
        ).font(
          .caption)
      }
      Text(NSLocalizedString("Cache letta  ", comment: "") + compact(totals.cache)).font(.caption)
        .foregroundStyle(.secondary)
    }.padding(13).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
  }
}
struct Panel: View {
  @ObservedObject var model: Model
  @ObservedObject var state: PanelState
  @State var tab = 0
  @State var weekly = true
  @State var key = ""
  @AppStorage("balance") var balance = ""
  @AppStorage("alerts") var alerts = false
  @AppStorage("auto") var auto = false
  var refresh: () -> Void
  var body: some View {
    Chrome(
      state: state, title: "TokenBar", icon: "chart.bar.fill", busy: model.loading.contains(true),
      refresh: {
        refresh()
        model.fetch()
      }
    ) {
      if state.compact && model.snapshot.providers.isEmpty {
        Button(model.snapshot.emptyText) { state.compact = false }.buttonStyle(.plain)
          .foregroundStyle(.secondary)
      } else if state.compact {
        HStack(spacing: 10) {
          ForEach(model.snapshot.providers, id: \.self) { i in
            let m = model.snapshot.meters[i]
            let q = m.active.max { $0.used < $1.used }
            Button {
              tab = 0
              state.compact = false
            } label: {
              VStack(alignment: .leading, spacing: 6) {
                Heading(i: i)
                HStack {
                  Text(q.map { ($0.stale ? "~" : "") + $0.percent } ?? compact(m.today.total)).font(
                    .headline)
                  Spacer()
                  Text(q?.label ?? NSLocalizedString("oggi", comment: "")).font(.caption)
                    .foregroundStyle(.secondary)
                }
                if q != nil {
                  GeometryReader { g in
                    ZStack(alignment: .leading) {
                      Capsule().fill(ink[i].opacity(0.15))
                      Capsule().fill(ink[i]).frame(width: g.size.width * (q?.used ?? 0) / 100)
                    }
                  }.frame(height: 5)
                }
              }.padding(10).background(
                .primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain)
          }
        }
      } else {
        BarTabs(selection: $tab)
        if model.snapshot.providers.isEmpty && tab != 2 {
          Text(model.snapshot.emptyText).foregroundStyle(.secondary).fixedSize(
            horizontal: false, vertical: true
          ).padding(.vertical, 10)
        } else if tab == 0 {
          Text(
            model.snapshot.providers.contains(where: { !model.snapshot.meters[$0].active.isEmpty })
              ? NSLocalizedString("QUOTA UTILIZZATA", comment: "")
              : NSLocalizedString("TOKEN LOCALI", comment: "")
          ).font(.caption2.bold()).tracking(1).foregroundStyle(.secondary)
          ForEach(model.snapshot.providers, id: \.self) { i in
            QuotaCard(
              i: i, m: model.snapshot.meters[i], history: model.history, message: model.messages[i])
          }
        } else if tab == 1 {
          Picker(NSLocalizedString("Periodo", comment: ""), selection: $weekly) {
            Text(NSLocalizedString("Oggi · ore", comment: "")).tag(false)
            Text(NSLocalizedString("Ultimi 7 giorni", comment: "")).tag(true)
          }.pickerStyle(.segmented).labelsHidden()
          ForEach(model.snapshot.providers, id: \.self) { i in
            ChartCard(i: i, m: model.snapshot.meters[i], weekly: weekly).id(weekly)
          }
          Text(
            NSLocalizedString(
              "Token elaborati su questo Mac, cache inclusa. Passa il puntatore sulle barre per i dettagli.",
              comment: "")
          ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else {
          VStack(alignment: .leading, spacing: 10) {
            MenuStylePicker()
            AppPreferences()
            Divider()
            Button(NSLocalizedString("Configura Codex e Claude Code…", comment: "")) {
              Suite.shared.openSetup()
            }
            Toggle(
              NSLocalizedString("Avvisi all’80%, 90% e 100%", comment: ""),
              isOn: Binding(get: { alerts }, set: { model.action?($0 ? "alerts" : "silent") }))
            Toggle(NSLocalizedString("Aggiorna le quote automaticamente", comment: ""), isOn: $auto)
            Text(
              NSLocalizedString(
                "Controllo ogni 2–15 min in base all’attività. Il simbolo ~ indica dati più vecchi di 16 min.",
                comment: "")
            ).font(.caption).foregroundStyle(.secondary).fixedSize(
              horizontal: false, vertical: true)
            if !model.notice.isEmpty {
              Text(model.notice).foregroundStyle(.orange).font(.caption).fixedSize(
                horizontal: false, vertical: true)
            }
          }.toggleStyle(.switch).controlSize(.small)
          if model.snapshot.providers.contains(1) || !model.secret.isEmpty {
            Divider()
            HStack {
              Text(NSLocalizedString("API Anthropic", comment: "")).bold()
              Spacer()
              Text(model.costs).foregroundStyle(.secondary)
            }
            Text(NSLocalizedString("Spesa organizzazione · mese UTC · ogni 15 min", comment: ""))
              .font(.caption)
            if model.secret.isEmpty {
              HStack {
                SecureField(NSLocalizedString("Admin API key", comment: ""), text: $key)
                Button(NSLocalizedString("Collega", comment: "")) {
                  model.connect(key)
                  key = ""
                }.disabled(!key.hasPrefix("sk-ant-admin"))
              }
              Text(NSLocalizedString("Chiave in memoria fino alla chiusura dell’app.", comment: ""))
                .font(.caption).foregroundStyle(
                  .secondary)
            } else {
              Button(NSLocalizedString("Scollega", comment: "")) { model.connect("") }
            }
            HStack {
              Text(NSLocalizedString("Saldo manuale USD", comment: ""))
              TextField(0.0.formatted(.number.precision(.fractionLength(2))), text: $balance).frame(
                width: 85)
              Spacer()
              Link(
                "Console", destination: URL(string: "https://platform.claude.com/settings/billing")!
              )
            }
            Text(
              NSLocalizedString(
                "Il saldo è manuale. Le quote degli abbonamenti sono separate dai costi API.",
                comment: "")
            )
            .font(
              .caption
            ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          }
        }
        Divider()
        HStack {
          Text(
            model.snapshot.checked.map {
              NSLocalizedString("Lettura locale · ", comment: "") + clock($0)
            }
              ?? NSLocalizedString("Analisi dei registri…", comment: "")
          ).foregroundStyle(.secondary)
          if model.snapshot.errors {
            Text(NSLocalizedString("Dati parziali", comment: "")).foregroundStyle(.orange)
          }
          Spacer()
          SuiteButton()
          Button(NSLocalizedString("Esci", comment: "")) { NSApp.terminate(nil) }.buttonStyle(
            .plain)
        }.font(.caption)
      }
    }
  }
}
