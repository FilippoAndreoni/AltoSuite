import Carbon
import ServiceManagement
import SwiftUI

struct Panel: View {
  @ObservedObject var h: History
  @ObservedObject var state: PanelState
  @State var tab = 0
  @State var query = ""
  @State var confirm = false
  @State var login = SMAppService.mainApp.status == .enabled
  @AppStorage("showCount") var showCount = false
  @AppStorage("shortcut") var shortcut = true
  @FocusState var focused: Bool
  var filtered: [Clip] {
    h.clips.filter {
      (state.compact || tab != 1 || $0.star)
        && (query.isEmpty || $0.title.localizedCaseInsensitiveContains(query)
          || $0.kind.localizedCaseInsensitiveContains(query))
    }
  }
  func use(_ c: Clip, plain: Bool = false) {
    if h.copy(c, plain: plain) && !state.pinned {
      query = ""
      state.action("hide")
    }
  }
  func row(_ c: Clip) -> some View {
    HStack(spacing: 9) {
      Button {
        use(c, plain: NSEvent.modifierFlags.contains(.option))
      } label: {
        HStack(spacing: 10) {
          Group {
            if let preview = c.preview {
              Image(nsImage: preview).resizable().scaledToFit().clipShape(
                RoundedRectangle(cornerRadius: 5))
            } else {
              Image(systemName: c.symbol).font(.system(size: 15, weight: .medium)).foregroundStyle(
                brand)
            }
          }.frame(width: 30, height: 30).background(
            brand.opacity(0.10), in: RoundedRectangle(cornerRadius: 8))
          VStack(alignment: .leading, spacing: 4) {
            Text(verbatim: String(c.title.prefix(160))).lineLimit(1).fontWeight(.medium)
            if !state.compact {
              HStack {
                Text(c.kind)
                Text("·")
                TimelineView(.periodic(from: c.date, by: 60)) { context in
                  Text(clipAge(c.date, now: context.date))
                }
              }.font(.caption).foregroundStyle(.secondary)
            }
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.contentShape(Rectangle())
      }.help("Copia · ⌥ clic per il solo testo")
      Button {
        if let i = h.clips.firstIndex(where: { $0.id == c.id }) {
          h.clips[i].star.toggle()
          h.prune()
          h.save()
        }
      } label: {
        Image(systemName: c.star ? "star.fill" : "star").foregroundStyle(
          c.star ? brand : Color.secondary)
      }.help("Preferiti")
      Button {
        h.clips.removeAll { $0.id == c.id }
        h.save()
      } label: {
        Image(systemName: "xmark").font(.caption).foregroundStyle(.secondary)
      }.help("Elimina")
    }.buttonStyle(.plain).padding(.horizontal, 10).frame(height: state.compact ? 40 : 56)
      .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
      .contextMenu {
        Button("Copia") { use(c) }
        if c.files.isEmpty && c.image == nil {
          Button("Copia senza formattazione") { use(c, plain: true) }
        }
      }
  }
  var settings: some View {
    VStack(alignment: .leading, spacing: 12) {
      Toggle(
        "Modalità privata · sospendi raccolta",
        isOn: Binding(get: { h.paused }, set: { _ in h.toggle() }))
      Picker("Conserva per", selection: $h.days) {
        Text("24 ore").tag(1)
        Text("7 giorni").tag(7)
        Text("30 giorni").tag(30)
      }.pickerStyle(.segmented)
      Text(
        "Fino a 100 elementi e 32 MB in locale. I preferiti non scadono. I file restano nella posizione originale."
      ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      Divider()
      Toggle("Mostra conteggio nella barra", isOn: $showCount)
      Toggle("Scorciatoia globale  ⇧⌘V", isOn: $shortcut)
      Toggle(
        "Avvia al login",
        isOn: Binding(
          get: { login },
          set: { value in
            do {
              if value {
                try SMAppService.mainApp.register()
              } else {
                try SMAppService.mainApp.unregister()
              }
            } catch { h.message = "Controlla Elementi login" }
            login = SMAppService.mainApp.status == .enabled
          }))
      Divider()
      HStack {
        Text("App escluse").fontWeight(.semibold)
        Spacer()
        Menu("Aggiungi") {
          ForEach(
            NSWorkspace.shared.runningApplications.filter {
              $0.activationPolicy == .regular && $0.bundleIdentifier != nil && !$0.isTerminated
            }, id: \.processIdentifier
          ) { a in
            Button(a.localizedName ?? "App") {
              if let id = a.bundleIdentifier?.lowercased(), !h.blocked.contains(id) {
                h.blocked.append(id)
              }
            }
          }
        }.fixedSize()
      }
      Text(
        "Esclude le copie quando l’app è in primo piano e ignora gli appunti marcati come riservati. Altri dati sensibili possono essere salvati."
      ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if !h.blocked.isEmpty {
        ScrollView {
          ForEach(h.blocked, id: \.self) { id in
            HStack {
              Text(id).lineLimit(1)
              Spacer()
              Button("Rimuovi") { h.blocked.removeAll { $0 == id } }
            }
          }
        }.frame(height: 54)
      }
      Divider()
      Button("Elimina cronologia e preferiti", role: .destructive) { confirm = true }.disabled(
        h.clips.isEmpty
      )
      .alert("Eliminare anche i preferiti?", isPresented: $confirm) {
        Button("Annulla", role: .cancel) {}
        Button("Elimina tutto", role: .destructive) {
          h.clips = []
          h.save()
          h.message = ""
        }
      }
    }.toggleStyle(.switch).controlSize(.small)
  }
  var list: some View {
    VStack(spacing: 10) {
      HStack {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField("Cerca negli appunti", text: $query).textFieldStyle(.plain).focused($focused)
          .onSubmit { if let c = filtered.first { use(c) } }
        if !query.isEmpty {
          Button {
            query = ""
          } label: {
            Image(systemName: "xmark.circle.fill")
          }.buttonStyle(.plain)
        }
      }.padding(9).background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
      if h.paused {
        HStack {
          Image(systemName: "pause.circle.fill").foregroundStyle(.orange)
          Text("Raccolta in pausa")
          Spacer()
          Button("Attiva") { h.toggle() }.buttonStyle(.borderedProminent)
        }
      }
      if filtered.isEmpty {
        if !state.compact {
          VStack(spacing: 8) {
            Image(systemName: tab == 1 ? "star" : "doc.on.clipboard").font(.title).foregroundStyle(
              brand)
            Text(
              !query.isEmpty
                ? "Nessun risultato"
                : tab == 1
                  ? "Nessun preferito"
                  : h.paused ? "La tua cronologia locale" : "Copia qualcosa per iniziare"
            ).font(.headline)
            if query.isEmpty && tab == 0 {
              Text(
                h.paused
                  ? "Con Attiva salvi le nuove copie sul Mac per \(h.days == 1 ? "24 ore":"\(h.days) giorni"). I preferiti restano. Metti in pausa prima di copiare dati sensibili."
                  : "Anche da iPhone con Handoff. Se la copia non compare, usa il pulsante Appunti in alto."
              ).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            }
          }.padding(18).frame(maxWidth: .infinity).background(
            .primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14))
        }
      } else {
        ScrollView { LazyVStack(spacing: 6) { ForEach(filtered) { c in row(c) } } }.frame(
          height: CGFloat(min(filtered.count, state.compact ? 3 : 5)) * (state.compact ? 46 : 62)
            - 6)
      }
    }
  }
  var body: some View {
    Chrome(
      state: state, title: "ClipBar", icon: "doc.on.clipboard.fill", busy: false,
      refresh: { h.read(manual: true) }
    ) {
      if !state.compact {
        BarTabs(selection: $tab)
      }
      if tab == 2 && !state.compact { settings } else { list }
      if !state.compact || !h.message.isEmpty {
        Divider()
        HStack {
          Text(
            h.message.isEmpty
              ? (h.paused ? "Privata" : "\(h.clips.count) / 100  ·  Clic per copiare") : h.message
          ).foregroundStyle(.secondary).lineLimit(2)
          Spacer()
          if !h.paused { Button("Pausa") { h.toggle() } }
          SuiteButton()
          Button("Esci") { NSApp.terminate(nil) }
        }.buttonStyle(.plain).font(.caption.weight(.medium))
      }
    }.onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
      if tab != 2 || state.compact { focused = true }
    }
  }
}

final class Delegate: NSObject, NSApplicationDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let pop = PanelHost()
  let h = History()
  var key: EventHotKeyRef?
  var binding: Bool?
  @objc func toggle() { if pop.visible { pop.hide() } else { pop.show() } }
  func tick() {
    h.poll()
    let defaults = UserDefaults.standard
    if binding != defaults.bool(forKey: "shortcut") {
      binding = defaults.bool(forKey: "shortcut")
      if let key {
        UnregisterEventHotKey(key)
        self.key = nil
      }
      if binding == true
        && RegisterEventHotKey(
          UInt32(kVK_ANSI_V), UInt32(cmdKey | shiftKey),
          EventHotKeyID(signature: 0x434c_4950, id: 1), GetApplicationEventTarget(), 0, &key)
          != noErr
      {
        h.message = "⇧⌘V già in uso"
      }
    }
    guard let b = item.button else { return }
    let icon = h.paused ? "clipboard" : "doc.on.clipboard"
    let tip = h.paused ? "ClipBar · In pausa" : "ClipBar · Cronologia attiva"
    if b.toolTip != tip {
      b.image = NSImage(systemSymbolName: icon, accessibilityDescription: "ClipBar")
      b.toolTip = tip
    }
    let title = defaults.bool(forKey: "showCount") ? " \(h.clips.count)" : ""
    if b.title != title { b.title = title }
  }
  func applicationDidFinishLaunching(_ notification: Notification) {
    UserDefaults.standard.register(defaults: ["shortcut": true])
    Suite.shared.launch { [weak self] in self?.pop.show() }
    guard let b = item.button else { return }
    b.target = self
    b.action = #selector(toggle)
    b.imagePosition = .imageLeading
    pop.configure(b, Panel(h: h, state: pop.state))
    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, ptr in
        if let ptr { Unmanaged<Delegate>.fromOpaque(ptr).takeUnretainedValue().toggle() }
        return noErr
      }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
    tick()
    Timer.scheduledTimer(withTimeInterval: 0.65, repeats: true) { _ in self.tick() }
    if CommandLine.arguments.contains("--preview") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.pop.show() }
    }
  }
}
let app = NSApplication.shared
if let id = Bundle.main.bundleIdentifier,
  NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1
{
  exit(0)
}
let delegate = Delegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()

func clipAge(_ date: Date, now: Date) -> String {
  let minutes = max(0, Int(now.timeIntervalSince(date) / 60))
  switch minutes {
  case 0: return "ora"
  case 1: return "un minuto fa"
  case 2..<60: return "\(minutes) minuti fa"
  case 60..<120: return "un’ora fa"
  case 120..<1440: return "\(minutes / 60) ore fa"
  case 1440..<2880: return "un giorno fa"
  default: return "\(minutes / 1440) giorni fa"
  }
}
