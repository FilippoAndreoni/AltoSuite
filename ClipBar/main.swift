import Carbon
import ServiceManagement
import SwiftUI

struct Panel: View {
  @ObservedObject var h: History
  @ObservedObject var state: PanelState
  @ObservedObject var m: Shelf
  @State var favorites = false
  @AppStorage("openOnDrag") var openOnDrag = true
  @State var query = ""
  @State var confirm = false
  @AppStorage("shortcut") var shortcut = true
  @FocusState var focused: Bool
  var filtered: [Clip] {
    h.clips.filter {
      (!favorites || $0.star)
        && (query.isEmpty || $0.displayTitle.localizedCaseInsensitiveContains(query)
          || $0.displayKind.localizedCaseInsensitiveContains(query))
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
            Text(verbatim: String(c.displayTitle.prefix(160))).lineLimit(1).fontWeight(.medium)
            if !state.compact {
              HStack {
                Text(c.displayKind)
                Text("·")
                TimelineView(.periodic(from: c.date, by: 60)) { context in
                  Text(clipAge(c.date, now: context.date))
                }
              }.font(.caption).foregroundStyle(.secondary)
            }
          }.frame(maxWidth: .infinity, alignment: .leading)
        }.contentShape(Rectangle())
      }.help(NSLocalizedString("Copia · ⌥ clic per il solo testo", comment: ""))
      Button {
        if let i = h.clips.firstIndex(where: { $0.id == c.id }) {
          h.clips[i].star.toggle()
          h.prune()
          h.save()
        }
      } label: {
        Image(systemName: c.star ? "star.fill" : "star").foregroundStyle(
          c.star ? brand : Color.secondary)
      }.help(NSLocalizedString("Preferiti", comment: ""))
      Button {
        h.clips.removeAll { $0.id == c.id }
        h.save()
      } label: {
        Image(systemName: "xmark").font(.caption).foregroundStyle(.secondary)
      }.help(NSLocalizedString("Elimina", comment: ""))
    }.buttonStyle(.plain).padding(.horizontal, 10).frame(height: state.compact ? 40 : 56)
      .background(.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 12))
      .contextMenu {
        Button(NSLocalizedString("Copia", comment: "")) { use(c) }
        if c.files.isEmpty && c.image == nil {
          Button(NSLocalizedString("Copia senza formattazione", comment: "")) {
            use(c, plain: true)
          }
        }
      }
  }
  var settings: some View {
    VStack(alignment: .leading, spacing: 12) {
      Toggle(
        NSLocalizedString("Modalità privata · sospendi raccolta", comment: ""),
        isOn: Binding(get: { h.paused }, set: { _ in h.toggle() }))
      Picker(NSLocalizedString("Conserva per", comment: ""), selection: $h.days) {
        Text(NSLocalizedString("24 ore", comment: "")).tag(1)
        Text(NSLocalizedString("7 giorni", comment: "")).tag(7)
        Text(NSLocalizedString("30 giorni", comment: "")).tag(30)
      }.pickerStyle(.segmented)
      Text(
        NSLocalizedString(
          "Fino a 100 elementi e 32 MB in locale. I preferiti non scadono. I file restano nella posizione originale.",
          comment: "")
      ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      Divider()
      MenuStylePicker()
      Toggle(NSLocalizedString("Scorciatoia globale  ⇧⌘V", comment: ""), isOn: $shortcut)
      AppPreferences()
      Divider()
      HStack {
        Text(NSLocalizedString("App escluse", comment: "")).fontWeight(.semibold)
        Spacer()
        Menu(NSLocalizedString("Aggiungi", comment: "")) {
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
        NSLocalizedString(
          "Esclude le copie quando l’app è in primo piano e ignora gli appunti marcati come riservati. Altri dati sensibili possono essere salvati.",
          comment: "")
      ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      if !h.blocked.isEmpty {
        ScrollView {
          ForEach(h.blocked, id: \.self) { id in
            HStack {
              Text(id).lineLimit(1)
              Spacer()
              Button(NSLocalizedString("Rimuovi", comment: "")) { h.blocked.removeAll { $0 == id } }
            }
          }
        }.frame(height: 54)
      }
      Divider()
      Button(NSLocalizedString("Elimina cronologia e preferiti", comment: ""), role: .destructive) {
        confirm = true
      }.disabled(
        h.clips.isEmpty
      )
      .alert(NSLocalizedString("Eliminare anche i preferiti?", comment: ""), isPresented: $confirm)
      {
        Button(NSLocalizedString("Annulla", comment: ""), role: .cancel) {}
        Button(NSLocalizedString("Elimina tutto", comment: ""), role: .destructive) {
          h.clips = []
          h.save()
          h.message = ""
        }
      }
      Toggle(
        NSLocalizedString("Apri Deposito trascinando sull’icona", comment: ""), isOn: $openOnDrag)
    }.toggleStyle(.switch).controlSize(.small)
  }
  var list: some View {
    VStack(spacing: 10) {
      HStack {
        Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
        TextField(NSLocalizedString("Cerca negli appunti", comment: ""), text: $query)
          .textFieldStyle(.plain).focused($focused)
          .onSubmit { if let c = filtered.first { use(c) } }
        Button {
          favorites.toggle()
        } label: {
          Image(systemName: favorites ? "star.fill" : "star").foregroundStyle(
            favorites ? brand : Color.secondary)
        }.buttonStyle(.plain).help(
          favorites
            ? NSLocalizedString("Tutti gli appunti", comment: "")
            : NSLocalizedString("Solo preferiti", comment: ""))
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
          Text(NSLocalizedString("Raccolta in pausa", comment: ""))
          Spacer()
          Button(NSLocalizedString("Attiva", comment: "")) { h.toggle() }.buttonStyle(
            .borderedProminent)
        }
      }
      if filtered.isEmpty {
        if !state.compact {
          VStack(spacing: 8) {
            Image(systemName: favorites ? "star" : "doc.on.clipboard").font(.title).foregroundStyle(
              brand)
            Text(
              !query.isEmpty
                ? NSLocalizedString("Nessun risultato", comment: "")
                : favorites
                  ? NSLocalizedString("Nessun preferito", comment: "")
                  : h.paused
                    ? NSLocalizedString("La tua cronologia locale", comment: "")
                    : NSLocalizedString("Copia qualcosa per iniziare", comment: "")
            ).font(.headline)
            if query.isEmpty && !favorites {
              Text(
                h.paused
                  ? String(
                    format: NSLocalizedString(
                      "Con Attiva salvi le nuove copie sul Mac per %@. I preferiti restano. Metti in pausa prima di copiare dati sensibili.",
                      comment: ""),
                    h.days == 1
                      ? NSLocalizedString("24 ore", comment: "")
                      : String(format: NSLocalizedString("%@ giorni", comment: ""), String(h.days)))
                  : NSLocalizedString(
                    "Anche da iPhone con Handoff. Se la copia non compare, usa il pulsante Appunti in alto.",
                    comment: "")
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
      state: state, title: "ClipBar", icon: "doc.on.clipboard.fill", deposit: m.tab == 1,
      busy: false,
      refresh: { if m.tab == 1 { m.pick() } else { h.read(manual: true) } }
    ) {
      if !state.compact {
        BarTabs(selection: $m.tab)
      }
      if m.tab == 1 {
        FilePanel(m: m, state: state)
      } else if m.tab == 2 && !state.compact {
        settings
      } else {
        list
      }
      if !state.compact || !h.message.isEmpty {
        Divider()
        HStack {
          Text(
            m.tab == 1
              ? m.label + NSLocalizedString(" · Temporaneo", comment: "")
              : h.message.isEmpty
                ? (h.paused
                  ? NSLocalizedString("Privata", comment: "")
                  : String(
                    format: NSLocalizedString("%@ / 100  ·  Clic per copiare", comment: ""),
                    "\(h.clips.count)")) : h.message
          ).foregroundStyle(.secondary).lineLimit(2)
          Spacer()
          if m.tab != 1 && !h.paused {
            Button(NSLocalizedString("Pausa", comment: "")) { h.toggle() }
          }
          SuiteButton()
          Button(NSLocalizedString("Esci", comment: "")) { NSApp.terminate(nil) }
        }.buttonStyle(.plain).font(.caption.weight(.medium))
      }
    }.onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
      if m.tab == 0 || state.compact { focused = true }
    }
  }
}

final class Delegate: NSObject, NSApplicationDelegate {
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
  let pop = PanelHost()
  let h = History()
  let m = Shelf(), target = Target(frame: .zero)
  func shortcutPressed() {
    if pop.visible && m.tab == 0 {
      pop.hide()
    } else {
      m.tab = 0
      if !pop.visible { pop.show() }
    }
  }
  var key: EventHotKeyRef?
  var binding: Bool?
  @objc func updateAppearance() { self.drawMenu() }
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
        h.message = NSLocalizedString("⇧⌘V già in uso", comment: "")
      }
    }
    drawMenu()
  }
  var lastMenu = ""
  func drawMenu() {
    guard let b = item.button else { return }
    let face = MenuFace.clip(h.clips.count, m.files.count, paused: h.paused)
    let key = face.full + String(MenuStyle.current.rawValue)
    guard lastMenu != key else { return }
    lastMenu = key
    face.apply(b)
    b.toolTip = "ClipBar · " + face.full
    b.setAccessibilityLabel(b.toolTip!)
  }
  func applicationDidFinishLaunching(_ notification: Notification) {
    UserDefaults.standard.register(defaults: ["shortcut": true, "openOnDrag": true])
    Suite.shared.launch { [weak self] in self?.pop.show() }
    MenuStyle.prepare(
      item, fallback: UserDefaults.standard.bool(forKey: "showCount") ? .medium : .icon)
    NotificationCenter.default.addObserver(
      self, selector: #selector(updateAppearance), name: .menuStyleChanged, object: nil)
    guard let b = item.button else { return }
    b.target = self
    b.action = #selector(toggle)
    b.imagePosition = .imageLeading
    pop.configure(b, Panel(h: h, state: pop.state, m: m))
    m.changed = { [weak self] in self?.drawMenu() }
    m.show = { [weak self] in if let self, !self.pop.visible { self.pop.show() } }
    pop.keepOpen = { [weak self] in self?.m.dialog == true }
    target.frame = b.bounds
    target.autoresizingMask = [.width, .height]
    target.clicked = { [weak self] in self?.toggle() }
    target.hover = { [weak self] flag in
      guard let self else { return }
      self.m.hover = flag
      if flag, UserDefaults.standard.bool(forKey: "openOnDrag") {
        self.m.tab = 1
        self.m.show()
      }
    }
    target.dropped = { [weak self] urls in
      self?.m.add(urls)
      self?.m.show()
    }
    b.addSubview(target)

    var spec = EventTypeSpec(
      eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
    InstallEventHandler(
      GetApplicationEventTarget(),
      { _, _, ptr in
        if let ptr { Unmanaged<Delegate>.fromOpaque(ptr).takeUnretainedValue().shortcutPressed() }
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
  case 0: return NSLocalizedString("ora", comment: "")
  case 1: return NSLocalizedString("un minuto fa", comment: "")
  case 2..<60: return String(format: NSLocalizedString("%@ minuti fa", comment: ""), "\(minutes)")
  case 60..<120: return NSLocalizedString("un’ora fa", comment: "")
  case 120..<1440:
    return String(format: NSLocalizedString("%@ ore fa", comment: ""), "\(minutes / 60)")
  case 1440..<2880: return NSLocalizedString("un giorno fa", comment: "")
  default:
    return String(format: NSLocalizedString("%@ giorni fa", comment: ""), "\(minutes / 1440)")
  }
}
