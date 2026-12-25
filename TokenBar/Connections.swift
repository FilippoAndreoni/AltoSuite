import SwiftUI

struct Connections: View {
  @State var status = ["", ""]
  @State var paths = ["", ""]
  @State var checking = false
  @AppStorage("auto") var auto = false
  let tools = ["codex", "claude"]
  let guides = [
    "https://developers.openai.com/codex/cli/", "https://code.claude.com/docs/it/quickstart",
  ]
  func scan(_ auth: Bool) {
    guard !checking else { return }
    let found = tools.map { (try? cliPath($0)) ?? "" }
    paths = found
    status = found.map {
      $0.isEmpty
        ? NSLocalizedString("Strumento non trovato", comment: "")
        : NSLocalizedString("Installato · accesso da verificare", comment: "")
    }
    guard auth else { return }
    checking = true
    DispatchQueue.global(qos: .utility).async {
      let result = found.enumerated().map { i, path in
        path.isEmpty ? NSLocalizedString("Strumento non trovato", comment: "") : loginState(path, i)
      }
      DispatchQueue.main.async {
        status = result
        checking = false
      }
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 13) {
      Text(
        NSLocalizedString(
          "I consumi provengono dai registri locali. Per aggiornare le quote serve l’accesso al rispettivo strumento. Puoi usarne anche uno solo.",
          comment: "")
      ).fixedSize(horizontal: false, vertical: true)
      ForEach(0..<2, id: \.self) { i in
        HStack {
          VStack(alignment: .leading, spacing: 3) {
            Text(i == 0 ? "Codex" : "Claude Code").fontWeight(.semibold)
            Text(status[i]).font(.caption).foregroundStyle(.secondary).help(paths[i])
          }
          Spacer()
          Menu(NSLocalizedString("Configura", comment: "")) {
            Button(NSLocalizedString("Guida ufficiale", comment: "")) {
              NSWorkspace.shared.open(URL(string: guides[i])!)
            }
            Button(NSLocalizedString("Scegli eseguibile…", comment: "")) {
              let picker = NSOpenPanel()
              picker.message =
                NSLocalizedString("Scegli soltanto il programma ufficiale ", comment: "") + tools[i]
                + NSLocalizedString(". TokenBar potrà eseguirlo con il tuo account.", comment: "")
              picker.canChooseDirectories = false
              if picker.runModal() == .OK, let url = picker.url, url.lastPathComponent == tools[i],
                FileManager.default.isExecutableFile(atPath: url.path)
              {
                UserDefaults.standard.set(url.path, forKey: "cli." + tools[i])
                scan(false)
              }
            }
            Button(NSLocalizedString("Rileva automaticamente", comment: "")) {
              UserDefaults.standard.removeObject(forKey: "cli." + tools[i])
              scan(false)
            }
          }.fixedSize().disabled(checking)
        }.padding(12).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
      }
      HStack {
        Button(
          checking
            ? NSLocalizedString("Verifica…", comment: "")
            : NSLocalizedString("Verifica accessi", comment: "")
        ) { scan(true) }.disabled(checking)
        Spacer()
        Toggle(NSLocalizedString("Aggiorna quote in automatico", comment: ""), isOn: $auto)
          .toggleStyle(.switch).controlSize(.small)
      }
      Text(
        NSLocalizedString(
          "Accedi prima in Codex o Claude Code. La verifica esegue il comando di stato locale. Per Claude serve un progetto già autorizzato per /usage.",
          comment: "")
      ).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
    }.onAppear { scan(false) }
  }
}
