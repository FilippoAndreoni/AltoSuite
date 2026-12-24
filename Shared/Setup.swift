import AppKit
import ServiceManagement
import Sparkle
import SwiftUI

final class Suite: ObservableObject {
  static let shared = Suite()
  let app = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as! String
  let defaults = UserDefaults.standard
  let updater = SPUStandardUpdaterController(
    startingUpdater: false, updaterDelegate: nil, userDriverDelegate: nil)
  var window: NSWindow?
  var blocked: () -> Bool = { false }
  var showBar: () -> Void = {}
  @Published var note = ""
  @Published var automatic = true
  @Published var login = false
  @Published var loginWarning = false
  var infoWindow: NSWindow?
  func refreshLogin() {
    let status = SMAppService.mainApp.status
    login = status == .enabled
    loginWarning = status == .requiresApproval
  }
  func setLogin(_ enabled: Bool) {
    defaults.set(true, forKey: "loginDefaultApplied")
    do {
      if enabled {
        if SMAppService.mainApp.status == .requiresApproval {
          SMAppService.openSystemSettingsLoginItems()
        } else if SMAppService.mainApp.status != .enabled {
          try SMAppService.mainApp.register()
        }
      } else {
        try SMAppService.mainApp.unregister()
      }
      refreshLogin()
    } catch {
      refreshLogin()
      loginWarning = true
    }
    NSLog("%@ login enabled=%d approval=%d", app, login, loginWarning)
  }
  func setAutomatic(_ enabled: Bool) {
    let u = updater.updater
    if enabled { u.automaticallyChecksForUpdates = true }
    u.automaticallyDownloadsUpdates = enabled
    if !enabled { u.automaticallyChecksForUpdates = false }
    automatic = u.automaticallyChecksForUpdates && u.automaticallyDownloadsUpdates
  }
  func launch(_ show: @escaping () -> Void) {
    showBar = show
    let preview = CommandLine.arguments.contains("--preview")
    if !preview {
      updater.startUpdater()
      automatic =
        updater.updater.automaticallyChecksForUpdates
        && updater.updater.automaticallyDownloadsUpdates
      refreshLogin()
      if !defaults.bool(forKey: "loginDefaultApplied"),
        !Bundle.main.bundlePath.hasPrefix("/Volumes/"),
        !Bundle.main.bundlePath.contains("/AppTranslocation/")
      {
        if login || loginWarning {
          defaults.set(true, forKey: "loginDefaultApplied")
        } else {
          setLogin(true)
        }
      }
      if !defaults.bool(forKey: "setupDone") {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.openSetup() }
      }
    }
    if CommandLine.arguments.contains("--info") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.open() }
    }
  }
  func open() {
    note = ""
    if infoWindow == nil {
      let w = NSWindow(contentViewController: NSHostingController(rootView: About(s: self)))
      w.styleMask = [.titled, .closable, .fullSizeContentView]
      w.title = "Info su " + app
      w.titleVisibility = .hidden
      w.titlebarAppearsTransparent = true
      w.isReleasedWhenClosed = false
      w.isMovableByWindowBackground = true
      w.setContentSize(NSSize(width: 286, height: 222))
      infoWindow = w
    }
    guard let w = infoWindow else { return }
    NSApp.activate(ignoringOtherApps: true)
    let screen =
      NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
    if let frame = screen?.visibleFrame {
      w.setFrameOrigin(
        NSPoint(x: round(frame.midX - w.frame.width / 2), y: round(frame.midY - w.frame.height / 2))
      )
    }
    w.makeKeyAndOrderFront(nil)
  }
  func openSetup() {
    NSApp.activate(ignoringOtherApps: true)
    if window == nil {
      let host = NSHostingController(rootView: Setup(s: self))
      let w = NSWindow(contentViewController: host)
      w.title = app
      w.styleMask = [.titled, .closable]
      w.isReleasedWhenClosed = false
      w.center()
      window = w
    }
    window?.makeKeyAndOrderFront(nil)
  }
  func close() {
    defaults.set(true, forKey: "setupDone")
    window?.close()
    showBar()
  }
  func uninstall() {
    if blocked() {
      note = "Attendi la fine dell’operazione in corso."
      return
    }
    let alert = NSAlert()
    alert.messageText = "Disinstallare \(app)?"
    alert.informativeText =
      "L’app e i suoi dati locali, inclusi cronologia e preferiti, verranno spostati nel Cestino. Le preferenze saranno azzerate e l’avvio al login disattivato. I file originali e gli account resteranno intatti."
    if Bundle.main.bundleIdentifier == "local.filippo.TokenBar" {
      alert.informativeText +=
        " La riga di stato di Claude Code installata da TokenBar sarà ripristinata."
    }
    alert.addButton(withTitle: "Annulla")
    alert.addButton(withTitle: "Disinstalla").hasDestructiveAction = true
    guard alert.runModal() == .alertSecondButtonReturn, !blocked(),
      let id = Bundle.main.bundleIdentifier
    else { return }
    let fm = FileManager.default
    let bundle = Bundle.main.bundleURL
    guard !bundle.path.hasPrefix("/Volumes/"), !bundle.path.contains("/AppTranslocation/"),
      bundle.pathExtension == "app"
    else {
      note = "Sposta l’app in Applicazioni prima di gestirla."
      return
    }
    do {
      if SMAppService.mainApp.status == .enabled || SMAppService.mainApp.status == .requiresApproval
      {
        try SMAppService.mainApp.unregister()
      }
      let library = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library")
      var paths = [
        "Caches/" + id, "HTTPStorages/" + id, "Saved Application State/" + id + ".savedState",
      ]
      if app == "NetBar" { paths.append("Application Support/NetBar") }
      if app == "ClipBar" { paths.append("Application Support/ClipBar") }
      if app == "TokenBar" {
        if id == "local.filippo.TokenBar" {
          let base = library.appendingPathComponent("Application Support/TokenBar")
          let settings = fm.homeDirectoryForCurrentUser.appendingPathComponent(
            ".claude/settings.json")
          let backup = base.appendingPathComponent("settings.before.json")
          let capture = base.appendingPathComponent("capture").path
          if fm.fileExists(atPath: settings.path),
            var config = try JSONSerialization.jsonObject(with: Data(contentsOf: settings))
              as? [String: Any], let status = config["statusLine"] as? [String: Any],
            let command = status["command"] as? String, command.contains(capture)
          {
            guard command == "'" + capture + "'",
              settings.resolvingSymlinksInPath().path == settings.path,
              let before = try JSONSerialization.jsonObject(with: Data(contentsOf: backup))
                as? [String: Any]
            else {
              note = "Verifica prima la riga di stato personalizzata di Claude Code."
              return
            }
            config["statusLine"] = before["statusLine"]
            let bytes = try JSONSerialization.data(
              withJSONObject: config, options: [.prettyPrinted, .sortedKeys])
            try bytes.write(to: settings, options: .atomic)
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: settings.path)
          }
          paths.append("Application Support/TokenBar")
        } else {
          paths.append("Application Support/TokenBar Beta")
        }
      }
      for path in paths {
        let url = library.appendingPathComponent(path)
        guard fm.fileExists(atPath: url.path) else { continue }
        guard url.resolvingSymlinksInPath().standardizedFileURL.path == url.standardizedFileURL.path
        else { throw CocoaError(.fileWriteNoPermission) }
        try fm.trashItem(at: url, resultingItemURL: nil)
      }
      try fm.trashItem(at: bundle, resultingItemURL: nil)
      defaults.removePersistentDomain(forName: id)
      defaults.synchronize()
      NSApp.terminate(nil)
    } catch { note = "Rimozione incompleta. " + error.localizedDescription }
  }
}
struct SuiteButton: View {
  var body: some View {
    Button {
      Suite.shared.open()
    } label: {
      Image(systemName: "info.circle").font(.system(size: 14, weight: .medium)).frame(
        width: 20, height: 16)
    }.buttonStyle(.plain).help("Informazioni sull’app").accessibilityLabel("Informazioni")
  }
}
struct About: View {
  @ObservedObject var s: Suite
  var body: some View {
    VStack(spacing: 5) {
      Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 64, height: 64)
      Text(s.app).font(.title2.bold())
      Text(
        "Versione "
          + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
      ).font(.caption).foregroundStyle(.secondary)
      Text("Creata da Filippo Andreoni").font(.callout.weight(.medium)).padding(.top, 3)
      if !s.note.isEmpty {
        Text(s.note).font(.caption).foregroundStyle(.orange).lineLimit(2).help(s.note)
      }
      Spacer(minLength: 0)
      Divider()
      HStack {
        Button("Disinstalla…") { s.uninstall() }.buttonStyle(.plain).foregroundStyle(.secondary)
          .font(.caption)
        Spacer()
        Button("Chiudi") { s.infoWindow?.close() }.keyboardShortcut(.defaultAction)
      }.padding(.top, 3)
    }.padding(.horizontal, 18).padding(.top, 16).padding(.bottom, 14).frame(width: 286, height: 222)
      .tint(brand)
  }
}
struct AppPreferences: View {
  @ObservedObject var s = Suite.shared
  var body: some View {
    VStack(alignment: .leading, spacing: 9) {
      Toggle("Avvia al login", isOn: Binding(get: { s.login }, set: s.setLogin))
      if s.loginWarning {
        Button("Verifica in Elementi login…") { SMAppService.openSystemSettingsLoginItems() }.font(
          .caption)
      }
      HStack {
        Toggle("Aggiornamenti automatici", isOn: Binding(get: { s.automatic }, set: s.setAutomatic))
          .help("Cerca e scarica le nuove versioni dell’app ogni giorno")
        Spacer()
          Button("Verifica ora") { s.updater.checkForUpdates(nil) }
      }
    }.toggleStyle(.switch).controlSize(.small)
      .onAppear { s.refreshLogin() }
      .onReceive(
        NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)
      ) { _ in s.refreshLogin() }
  }
}
struct Setup: View {
  @ObservedObject var s: Suite
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 12) {
        Image(
          systemName: s.app == "ToolBar"
            ? "wrench.and.screwdriver.fill"
            : s.app == "PowerBar"
              ? "bolt.fill"
              : s.app == "DropBar"
                ? "tray.and.arrow.down.fill"
                : s.app == "NetBar"
                  ? "arrow.up.arrow.down"
                  : s.app == "StatBar"
                    ? "waveform.path.ecg"
                    : s.app == "TokenBar" ? "chart.bar.fill" : "doc.on.clipboard.fill"
        )
        .font(.system(size: 24, weight: .semibold)).foregroundStyle(brand).frame(
          width: 46, height: 46
        ).background(brand.opacity(0.13), in: RoundedRectangle(cornerRadius: 13))
        VStack(alignment: .leading, spacing: 3) {
          Text(s.app).font(.title.bold())
          Text(
            "Configurazione  ·  "
              + (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                ?? "")
          ).foregroundStyle(.secondary)
        }
      }
      #if TOKENBAR
        Connections()
      #elseif POWERBAR
        Text(
          "Controlla carica, autonomia e potenza istantanea. Nella scheda Batteria trovi la capacità massima e i cicli rilevati da macOS."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "PowerBar legge i sensori senza modificare la ricarica. Le misure disponibili dipendono dal modello."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #elseif TOOLBAR
        Text(
          "Trascina file sull’icona degli strumenti. ToolBar propone le azioni compatibili e salva nuove copie nella cartella scelta."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "In Utilità trovi testo, codici QR, colori e conversioni. Le elaborazioni avvengono sul Mac."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #elseif DROPBAR
        Text(
          "Trascina file o cartelle sull’icona del vassoio. Dal deposito puoi trascinarli in un’altra app, copiarli o condividerli."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "Il deposito conserva riferimenti solo fino all’uscita. Gli strumenti esportano nuove copie. Rimuovere una voce lascia intatto l’originale."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #elseif NETBAR
        Text(
          "Le frecce indicano il traffico in tempo reale. I consumi partono dalla prima apertura e restano su questo Mac."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "Solo su richiesta, il ping contatta Cloudflare, l’IP pubblico usa ipify e il test di velocità usa i server di Apple. Il test può consumare molti dati."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #elseif CLIPBAR
        Text(
          "Apri la barra con ⇧⌘V. Premi Attiva per salvare le nuove copie sul Mac per 24 ore. I preferiti restano finché li elimini."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "Trascina file sull’icona per tenerli nel Deposito fino all’uscita. Clicca un appunto, poi usa ⌘V. Con ⌥ clic copi solo il testo. Metti in pausa prima di copiare informazioni riservate."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #else
        Text(
          "Seleziona CPU, memoria, temperatura o ventola per esplorare i grafici. In Energia trovi consumi e salute della batteria."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "Il monitoraggio è pronto. Sui modelli compatibili il controllo manuale sperimentale richiede l’autorizzazione di macOS. Per l’uso quotidiano lascia Automatico."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #endif
      Divider()
      HStack {
        Spacer()
        Button("Apri " + s.app) { s.close() }.keyboardShortcut(.defaultAction)
      }
    }.padding(24).frame(width: 455).fixedSize(horizontal: false, vertical: true).tint(brand)
  }
}
