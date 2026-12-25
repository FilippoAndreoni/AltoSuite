import AppKit
import SwiftUI

struct AppIdentity: Codable, Hashable {
  let name: String
  let bundle: String?
  static func identify(_ pid: Int32, fallback: String = "") -> Self {
    var path = [CChar](repeating: 0, count: 4096)
    let size = Int32(path.count)
    guard proc_pidpath(pid, &path, UInt32(size)) > 0 else {
      return Self(
        name: fallback.isEmpty ? NSLocalizedString("Processo di sistema", comment: "") : fallback,
        bundle: nil)
    }
    let file = String(cString: path)
    // The outermost bundle owns nested helper applications.
    if let end = file.range(of: ".app/") {
      let url = URL(fileURLWithPath: String(file[..<end.lowerBound]) + ".app")
      let id =
        (NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist"))?[
          "CFBundleIdentifier"] as? String)
      return Self(name: url.deletingPathExtension().lastPathComponent, bundle: id)
    }
    return Self(name: URL(fileURLWithPath: file).lastPathComponent, bundle: nil)
  }
}

struct ProcessLabel: View {
  let app: AppIdentity
  @State private var icon: NSImage?
  var body: some View {
    HStack(spacing: 6) {
      Group {
        if let icon {
          Image(nsImage: icon).resizable()
        } else {
          Image(systemName: "app.dashed").foregroundStyle(.secondary)
        }
      }.frame(width: 16, height: 16)
      Text(app.name).lineLimit(1).truncationMode(.middle).help(app.name)
    }.onAppear {
      guard let id = app.bundle,
        let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id)
      else { return }
      let image = NSWorkspace.shared.icon(forFile: url.path)
      icon = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { rect in
        image.draw(in: rect)
        return true
      }
    }
  }
}

struct ProcessKey: Hashable {
  let pid: Int32
  let start: UInt64
  init(_ pid: Int32, _ start: UInt64) {
    self.pid = pid
    self.start = start
  }
  static func read(_ pid: Int32) -> Self {
    var info = rusage_info_v2()
    _ = usageForPID(pid, &info)
    return Self(pid, info.ri_proc_start_abstime)
  }
}
