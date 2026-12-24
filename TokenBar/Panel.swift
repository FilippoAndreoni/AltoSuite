import AppKit
import SwiftUI

let brands = ["Codex", "Claude Code"]
let ink = [Color(red: 0.08, green: 0.64, blue: 0.59), Color(red: 0.92, green: 0.46, blue: 0.27)]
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
        Text(compact(m.today.total) + " oggi").foregroundStyle(.secondary).font(.caption).help(
          "Token locali, cache inclusa")
      }
      if m.active.isEmpty {
        Text(compact(m.week.total) + " token negli ultimi 7 giorni").font(.caption).foregroundStyle(
          .secondary)
      }
      ForEach(m.active, id: \.minutes) { q in
        VStack(alignment: .leading, spacing: 5) {
          HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(q.percent).font(.system(size: 20, weight: .semibold, design: .rounded))
            Text("su \(q.label)").foregroundStyle(.secondary)
            Spacer()
            Text("Rinnovo " + clock(q.reset)).foregroundStyle(.secondary).font(.caption)
          }
          GeometryReader { g in
            ZStack(alignment: .leading) {
              Capsule().fill(ink[i].opacity(0.15))
              Capsule().fill(q.used >= 90 ? Color.red : q.used >= 80 ? Color.orange : ink[i]).frame(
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
              + (oldest.stale ? " · dato da aggiornare" : ""))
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
          .help("\(totals.total) token")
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
            .help("\(values[k]) token")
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
          (weekly ? "Giorno \(cal.component(.day,from:days[k]))" : "Ore \(k):00") + " · "
            + values[k].formatted() + " token"
        ).font(.caption.bold())
      } else {
        Text("Input  " + compact(totals.input) + "     Output  " + compact(totals.output)).font(
          .caption)
      }
      Text("Cache letta  " + compact(totals.cache)).font(.caption).foregroundStyle(.secondary)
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
                  Text(q?.label ?? "oggi").font(.caption).foregroundStyle(.secondary)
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
        Picker("Vista", selection: $tab) {
          Text("Quote").tag(0)
          Text("Token").tag(1)
          Text("Impostazioni").tag(2)
        }.pickerStyle(.segmented).labelsHidden()
        if model.snapshot.providers.isEmpty && tab != 2 {
          Text(model.snapshot.emptyText).foregroundStyle(.secondary).fixedSize(
            horizontal: false, vertical: true
          ).padding(.vertical, 10)
        } else if tab == 0 {
          Text(
            model.snapshot.providers.contains(where: { !model.snapshot.meters[$0].active.isEmpty })
              ? "QUOTA UTILIZZATA" : "TOKEN LOCALI"
          ).font(.caption2.bold()).tracking(1).foregroundStyle(.secondary)
          ForEach(model.snapshot.providers, id: \.self) { i in
            QuotaCard(
              i: i, m: model.snapshot.meters[i], history: model.history, message: model.messages[i])
          }
        } else if tab == 1 {
          Picker("Periodo", selection: $weekly) {
            Text("Oggi · ore").tag(false)
            Text("Ultimi 7 giorni").tag(true)
          }.pickerStyle(.segmented).labelsHidden()
          ForEach(model.snapshot.providers, id: \.self) { i in
            ChartCard(i: i, m: model.snapshot.meters[i], weekly: weekly).id(weekly)
          }
          Text(
            "Token elaborati su questo Mac, cache inclusa. Passa il puntatore sulle barre per i dettagli."
          ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        } else {
          VStack(alignment: .leading, spacing: 10) {
            Toggle(
              "Avvia al login",
              isOn: Binding(get: { model.login }, set: { model.action?($0 ? "login" : "logout") }))
            Toggle(
              "Avvisi all’80%, 90% e 100%",
              isOn: Binding(get: { alerts }, set: { model.action?($0 ? "alerts" : "silent") }))
            Toggle("Aggiorna le quote automaticamente", isOn: $auto)
            Text(
              "Controllo ogni 2–15 min in base all’attività. Il simbolo ~ indica dati più vecchi di 16 min."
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
              Text("API Anthropic").bold()
              Spacer()
              Text(model.costs).foregroundStyle(.secondary)
            }
            Text("Spesa organizzazione · mese UTC · ogni 15 min").font(.caption)
            if model.secret.isEmpty {
              HStack {
                SecureField("Admin API key", text: $key)
                Button("Collega") {
                  model.connect(key)
                  key = ""
                }.disabled(!key.hasPrefix("sk-ant-admin"))
              }
              Text("Chiave in memoria fino alla chiusura dell’app.").font(.caption).foregroundStyle(
                .secondary)
            } else {
              Button("Scollega") { model.connect("") }
            }
            HStack {
              Text("Saldo manuale USD")
              TextField("0,00", text: $balance).frame(width: 85)
              Spacer()
              Link(
                "Console", destination: URL(string: "https://platform.claude.com/settings/billing")!
              )
            }
            Text("Il saldo è manuale. Le quote degli abbonamenti sono separate dai costi API.")
              .font(
                .caption
              ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
          }
        }
        Divider()
        HStack {
          Text(
            model.snapshot.checked.map { "Lettura locale · " + clock($0) }
              ?? "Analisi dei registri…"
          ).foregroundStyle(.secondary)
          if model.snapshot.errors { Text("Dati parziali").foregroundStyle(.orange) }
          Spacer()
          Button("Esci") { NSApp.terminate(nil) }.buttonStyle(.plain)
        }.font(.caption)
      }
    }
  }
}
