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
  @Published var automatic = false
  func launch(_ show: @escaping () -> Void) {
    showBar = show
    updater.startUpdater()
    automatic = updater.updater.automaticallyChecksForUpdates
    if !defaults.bool(forKey: "setupDone") {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { self.open() }
    }
  }
  func open() {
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
      note = "Termina prima la regolazione della ventola."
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
      Image(systemName: "gearshape").frame(width: 20, height: 16)
    }
    .buttonStyle(.plain).help("Configurazione, aggiornamenti e disinstallazione")
    .accessibilityLabel("Gestisci app")
  }
}
struct Setup: View {
  @ObservedObject var s: Suite
  var body: some View {
    VStack(alignment: .leading, spacing: 16) {
      HStack(spacing: 12) {
        Image(
          systemName: s.app == "StatBar"
            ? "waveform.path.ecg" : s.app == "TokenBar" ? "chart.bar.fill" : "doc.on.clipboard.fill"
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
      #elseif CLIPBAR
        Text(
          "Apri la barra con ⇧⌘V. Premi Attiva per salvare le nuove copie sul Mac per 24 ore. I preferiti restano finché li elimini."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "Clicca una voce, poi usa ⌘V. Con ⌥ clic copi solo il testo. Metti in pausa prima di copiare informazioni riservate."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #else
        Text(
          "Seleziona CPU, memoria, temperatura o ventola per esplorare i grafici. Personalizza i valori visibili dalle impostazioni."
        ).fixedSize(horizontal: false, vertical: true)
        Text(
          "Il monitoraggio è pronto. Sui modelli compatibili il controllo manuale sperimentale richiede l’autorizzazione di macOS. Per l’uso quotidiano lascia Automatico."
        ).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
      #endif
      Divider()
      HStack {
        Toggle(
          "Cerca aggiornamenti ogni giorno",
          isOn: Binding(
            get: { s.automatic },
            set: {
              s.automatic = $0
              s.updater.updater.automaticallyChecksForUpdates = $0
            })
        ).toggleStyle(.switch).controlSize(.small)
        Spacer()
        Button("Verifica ora") { s.updater.checkForUpdates(nil) }
      }
      if !s.note.isEmpty {
        Text(s.note).font(.caption).foregroundStyle(.red).fixedSize(
          horizontal: false, vertical: true)
      }
      HStack {
        Button("Disinstalla…") { s.uninstall() }.buttonStyle(.plain).foregroundStyle(.secondary)
        Spacer()
        Button("Apri " + s.app) { s.close() }.keyboardShortcut(.defaultAction)
      }
    }.padding(24).frame(width: 455).fixedSize(horizontal: false, vertical: true).tint(brand)
  }
}
