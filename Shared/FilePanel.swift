import SwiftUI

struct FilePanel: View {
  @ObservedObject var m: Shelf
  @ObservedObject var state: PanelState
  @AppStorage("openOnDrag") var openOnDrag = true
  @State var confirm = false
  var zone: some View {
    VStack(spacing: 8) {
      if !state.compact {
        Image(systemName: m.hover ? "tray.and.arrow.down.fill" : "plus.circle").font(
          .system(size: m.files.isEmpty ? 30 : 21, weight: .medium))
      }
      Text(
        m.hover
          ? NSLocalizedString("Rilascia qui", comment: "")
          : m.files.isEmpty
            ? NSLocalizedString("Trascina file o cartelle", comment: "")
            : NSLocalizedString("Aggiungi altri file", comment: "")
      ).font(.headline)
      if !state.compact && m.files.isEmpty {
        #if TOOLBAR
          Text(NSLocalizedString("Incolla con ⌘V oppure fai clic per scegliere", comment: "")).font(
            .callout
          ).foregroundStyle(
            .secondary)
        #else
          Text(NSLocalizedString("Oppure fai clic per sceglierli dal Finder", comment: "")).font(
            .callout
          ).foregroundStyle(
            .secondary)
        #endif
      }
    }.foregroundStyle(brand).frame(maxWidth: .infinity).frame(
      height: state.compact ? 40 : m.files.isEmpty ? 139 : 72
    )
    .background(brand.opacity(m.hover ? 0.18 : 0.06), in: RoundedRectangle(cornerRadius: 14))
    .overlay(
      RoundedRectangle(cornerRadius: 14).stroke(
        brand.opacity(m.hover ? 1 : 0.55), style: StrokeStyle(lineWidth: 1.3, dash: [5, 4]))
    )
    .overlay(DropTarget(shelf: m)).accessibilityElement(children: .ignore).accessibilityLabel(
      NSLocalizedString("Aggiungi file", comment: "")
    ).accessibilityAddTraits(.isButton).accessibilityAction { m.pick() }
  }
  func toggle(_ url: URL) {
    if m.selection.contains(url) { m.selection.remove(url) } else { m.selection.insert(url) }
    m.message = ""
  }
  func row(_ url: URL) -> some View {
    let active = m.selection.contains(url)
    let exists = FileManager.default.fileExists(atPath: url.path)
    return HStack(spacing: 8) {
      Button {
        toggle(url)
      } label: {
        Image(systemName: active ? "checkmark.circle.fill" : "circle").foregroundStyle(
          active ? brand : Color.secondary)
      }.help(NSLocalizedString("Seleziona", comment: ""))
      HStack(spacing: 8) {
        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().frame(
          width: state.compact ? 22 : 30, height: state.compact ? 22 : 30)
        VStack(alignment: .leading, spacing: 3) {
          Text(verbatim: url.lastPathComponent).fontWeight(.medium).lineLimit(1).truncationMode(
            .middle)
          if !state.compact {
            Text(
              verbatim: exists
                ? url.deletingLastPathComponent().lastPathComponent
                : NSLocalizedString("Originale non disponibile", comment: "")
            ).font(.caption).lineLimit(1).foregroundStyle(exists ? Color.secondary : .orange)
          }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.overlay(FileSource(urls: active ? m.chosen : [url], tap: { toggle(url) })).help(
        NSLocalizedString("Trascina per copiare · Clic per selezionare", comment: ""))
      #if TOOLBAR
        if let i = m.files.firstIndex(of: url), i > 0 {
          Button {
            m.files.swapAt(i, i - 1)
          } label: {
            Image(systemName: "arrow.up")
          }.help(NSLocalizedString("Sposta in alto", comment: ""))
        }
      #endif
      Button {
        NSWorkspace.shared.activateFileViewerSelecting([url])
      } label: {
        Image(systemName: "magnifyingglass")
      }.disabled(!exists).help(NSLocalizedString("Mostra nel Finder", comment: ""))
      Button {
        m.remove([url])
      } label: {
        Image(systemName: "xmark").font(.caption)
      }.help(NSLocalizedString("Rimuovi dal deposito", comment: ""))
    }.buttonStyle(.plain).padding(.horizontal, 10).frame(height: state.compact ? 36 : 52)
      .background(
        active ? brand.opacity(0.13) : Color.primary.opacity(0.055),
        in: RoundedRectangle(cornerRadius: 11))
  }
  #if TOOLBAR
    var limit: Int { 2 }
    let guide = NSLocalizedString(
      "Aggiungi immagini, PDF, video o cartelle. Qui compariranno le azioni compatibili.",
      comment: "")
  #else
    var limit: Int { 4 }
    let guide =
      NSLocalizedString(
        "Trascina le voci dal deposito in un’altra app. Gli originali rimangono al loro posto.",
        comment: "")
  #endif
  var shelf: some View {
    VStack(spacing: 10) {
      zone
      if m.files.isEmpty {
        if !state.compact {
          HStack(alignment: .top, spacing: 10) {
            Image(systemName: "tray.full.fill").foregroundStyle(brand)
            Text(
              guide
            ).font(.callout).foregroundStyle(.secondary).fixedSize(
              horizontal: false, vertical: true)
          }.padding(12).background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
        }
      } else {
        ScrollView { LazyVStack(spacing: 6) { ForEach(m.files, id: \.self) { url in row(url) } } }
          .frame(
            height: CGFloat(min(m.files.count, state.compact ? 3 : limit))
              * (state.compact ? 42 : 58)
              - 6)
        HStack {
          #if CLIPBAR
            Button {
              m.copy()
            } label: {
              Label(NSLocalizedString("Copia", comment: ""), systemImage: "doc.on.doc")
            }
            ShareLink(items: m.chosen) {
              Label(NSLocalizedString("Condividi", comment: ""), systemImage: "square.and.arrow.up")
            }
          #else
            Text(NSLocalizedString("Ordine dall’alto in basso", comment: "")).font(.caption)
              .foregroundStyle(.secondary)
          #endif
          Spacer()
          if !m.selection.isEmpty {
            Button(NSLocalizedString("Deseleziona", comment: "")) { m.selection = [] }.buttonStyle(
              .plain)
          } else {
            Button(NSLocalizedString("Svuota", comment: "")) { confirm = true }.buttonStyle(.plain)
          }
        }.controlSize(.small).alert(
          NSLocalizedString("Rimuovere tutti i file dall’elenco?", comment: ""),
          isPresented: $confirm
        ) {
          Button(NSLocalizedString("Annulla", comment: ""), role: .cancel) {}
          Button(NSLocalizedString("Svuota", comment: "")) { m.remove(m.files) }
        } message: {
          Text(NSLocalizedString("I file originali resteranno al loro posto.", comment: ""))
        }
      }
    }
  }
  var body: some View {
    shelf
    if !m.message.isEmpty {
      Text(m.message).font(.caption).foregroundStyle(.secondary).lineLimit(3)
    }
  }
}
