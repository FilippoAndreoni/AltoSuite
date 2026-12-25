import SwiftUI

final class Shelf: ObservableObject {
  @Published var files = [URL]()
  @Published var selection = Set<URL>()
  @Published var message = ""
  @Published var busy = false
  @Published var hover = false
  @Published var tab = 0
  var dialog = false
  var changed: () -> Void = {}
  var show: () -> Void = {}
  var chosen: [URL] { selection.isEmpty ? files : files.filter { selection.contains($0) } }
  var label: String {
    selection.isEmpty
      ? (files.count == 1
        ? NSLocalizedString("1 elemento", comment: "")
        : String(format: NSLocalizedString("%@ elementi", comment: ""), "\(files.count)"))
      : (selection.count == 1
        ? NSLocalizedString("1 selezionato", comment: "")
        : String(format: NSLocalizedString("%@ selezionati", comment: ""), "\(selection.count)"))
  }
  func add(_ items: [URL]) {
    var added = [URL]()
    for u in items where u.isFileURL {
      let file = u.standardizedFileURL
      if !files.contains(file) && !added.contains(file) { added.append(file) }
    }
    #if TOOLBAR
      files += added
    #else
      files = added + files
    #endif
    selection = []
    #if CLIPBAR
      tab = 1
    #else
      tab = 0
    #endif
    message = added.isEmpty ? NSLocalizedString("Già in elenco", comment: "") : ""
    changed()
  }
  func remove(_ list: [URL]) {
    files.removeAll { list.contains($0) }
    selection.subtract(list)
    message = ""
    changed()
  }
  func pick() {
    dialog = true
    defer {
      dialog = false
      show()
    }
    NSApp.activate(ignoringOtherApps: true)
    let p = NSOpenPanel()
    p.canChooseFiles = true
    p.canChooseDirectories = true
    p.allowsMultipleSelection = true
    p.prompt = NSLocalizedString("Aggiungi", comment: "")
    if p.runModal() == .OK { add(p.urls) }
  }
  func copy() {
    guard chosen.allSatisfy({ FileManager.default.fileExists(atPath: $0.path) }) else {
      message = NSLocalizedString("File spostato o eliminato", comment: "")
      return
    }
    let p = NSPasteboard.general
    p.clearContents()
    message =
      p.writeObjects(chosen as [NSURL])
      ? NSLocalizedString("Copiati · Incolla con ⌘V", comment: "")
      : NSLocalizedString("Copia non riuscita", comment: "")
  }
  #if TOOLBAR
    @Published var text = ""
    @Published var utility = 0
    private var pastedImages = Set<URL>()
    func clearPastedImages() {
      for url in pastedImages { try? FileManager.default.removeItem(at: url) }
      pastedImages.removeAll()
    }
    func paste(_ board: NSPasteboard) {
      if let urls = board.readObjects(
        forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty
      {
        add(urls)
        return
      }
      if let data = board.data(forType: .png) ?? board.data(forType: .tiff) {
        do {
          guard let src = CGImageSourceCreateWithData(data as CFData, nil),
            let img = CGImageSourceCreateImageAtIndex(src, 0, nil)
          else { throw CocoaError(.fileReadCorruptFile) }
          let url = FileManager.default.temporaryDirectory.appendingPathComponent(
            "ToolBar-" + UUID().uuidString + ".png")
          let bytes = NSMutableData()
          guard let dest = CGImageDestinationCreateWithData(bytes, "public.png" as CFString, 1, nil)
          else { throw CocoaError(.fileWriteUnknown) }
          CGImageDestinationAddImage(dest, img, nil)
          guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
          try (bytes as Data).write(to: url, options: .withoutOverwriting)
          pastedImages.insert(url)
          add([url])
          return
        } catch {
          tab = 0
          message = NSLocalizedString("Immagine non leggibile", comment: "")
          return
        }
      }
      if let value = board.string(forType: .string), !value.isEmpty {
        if tab != 1 || utility > 1 { utility = 0 }
        text += value
        tab = 1
        return
      }
      tab = 0
      message = NSLocalizedString("Copia un file, un’immagine o del testo.", comment: "")
    }
    func finishExport(_ result: Result<[URL], Error>, inputs: [URL]) {
      busy = false
      switch result {
      case .success(let output):
        guard !output.isEmpty else {
          message = NSLocalizedString("Nessun file esportato", comment: "")
          return
        }
        remove(inputs)
        tab = 0
        let confirmation =
          NSLocalizedString("Salvato in ", comment: "")
          + output[0].deletingLastPathComponent().lastPathComponent
        message = confirmation
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
          if self?.message == confirmation { self?.message = "" }
        }
      case .failure(let error):
        message =
          NSLocalizedString("Esportazione non riuscita · ", comment: "")
          + error.localizedDescription
      }
    }
    func export(_ job: Job, _ options: Options = Options()) {
      let urls = chosen
      guard !busy, !urls.isEmpty, urls.allSatisfy(job.accepts) else { return }
      dialog = true
      NSApp.activate(ignoringOtherApps: true)
      let p = NSOpenPanel()
      p.canChooseFiles = false
      p.canChooseDirectories = true
      p.canCreateDirectories = true
      p.prompt = NSLocalizedString("Salva qui", comment: "")
      p.message = NSLocalizedString(
        "Scegli dove salvare le nuove copie. Gli originali rimangono invariati.", comment: "")
      let ok = p.runModal() == .OK
      dialog = false
      show()
      guard ok, let dir = p.url else { return }
      busy = true
      message = NSLocalizedString("Esportazione…", comment: "")
      DispatchQueue.global(qos: .userInitiated).async {
        let result = Result { try Export.run(job, urls: urls, dir: dir, options: options) }
        DispatchQueue.main.async {
          self.finishExport(result, inputs: urls)
        }
      }
    }
  #endif
}
final class Target: NSView {
  var hover: ((Bool) -> Void)?
  var dropped: (([URL]) -> Void)?
  var clicked: (() -> Void)?
  override init(frame: NSRect) {
    super.init(frame: frame)
    registerForDraggedTypes([.fileURL])
  }
  required init?(coder: NSCoder) { fatalError() }
  override func hitTest(_ point: NSPoint) -> NSView? {
    if superview is NSStatusBarButton, NSApp.currentEvent?.modifierFlags.contains(.command) == true
    {
      return nil
    }
    return super.hitTest(point)
  }
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with event: NSEvent) { clicked?() }
  override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    guard sender.draggingSourceOperationMask.contains(.copy) else { return [] }
    hover?(true)
    return .copy
  }
  override func draggingExited(_ sender: NSDraggingInfo?) { hover?(false) }
  override func draggingEnded(_ sender: NSDraggingInfo) { hover?(false) }
  override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    hover?(false)
    guard
      let urls = sender.draggingPasteboard.readObjects(
        forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !urls.isEmpty
    else { return false }
    dropped?(urls)
    return true
  }
}
struct DropTarget: NSViewRepresentable {
  let shelf: Shelf
  func makeNSView(context: Context) -> Target {
    let t = Target(frame: .zero)
    t.hover = { shelf.hover = $0 }
    t.clicked = { shelf.pick() }
    t.dropped = { shelf.add($0) }
    return t
  }
  func updateNSView(_ v: Target, context: Context) {}
}
final class Source: NSView, NSDraggingSource {
  var entries = [URL]()
  var tap: () -> Void = {}
  var start: NSPoint?
  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
  override func mouseDown(with event: NSEvent) { start = event.locationInWindow }
  override func mouseUp(with event: NSEvent) {
    if start != nil { tap() }
    start = nil
  }
  override func mouseDragged(with event: NSEvent) {
    guard let s = start, hypot(s.x - event.locationInWindow.x, s.y - event.locationInWindow.y) > 3
    else { return }
    start = nil
    let loc = convert(event.locationInWindow, from: nil)
    let items = entries.filter { FileManager.default.fileExists(atPath: $0.path) }.map { url in
      let item = NSDraggingItem(pasteboardWriter: url as NSURL)
      item.setDraggingFrame(
        NSRect(x: loc.x - 16, y: loc.y - 16, width: 32, height: 32),
        contents: NSWorkspace.shared.icon(forFile: url.path))
      return item
    }
    if !items.isEmpty { beginDraggingSession(with: items, event: event, source: self) }
  }
  func draggingSession(
    _ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext
  ) -> NSDragOperation { .copy }
}
struct FileSource: NSViewRepresentable {
  let urls: [URL], tap: () -> Void
  func makeNSView(context: Context) -> Source { Source(frame: .zero) }
  func updateNSView(_ view: Source, context: Context) {
    view.entries = urls
    view.tap = tap
  }
}
