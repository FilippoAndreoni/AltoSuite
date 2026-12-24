import PDFKit
import SwiftUI
import UniformTypeIdentifiers

let app = NSApplication.shared
let dir = FileManager.default.temporaryDirectory
let tmp = dir.appendingPathComponent(UUID().uuidString)
let fm = FileManager.default
try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
defer { try? fm.removeItem(at: tmp) }
let image = tmp.appendingPathComponent("Schermata.png")
let pdf = tmp.appendingPathComponent("Presentazione.pdf")
let txt = tmp.appendingPathComponent("Note.txt")
try fm.copyItem(at: URL(fileURLWithPath: CommandLine.arguments[1]), to: image)
try Data("NetBar test".utf8).write(to: txt)
let doc = PDFDocument()
doc.insert(PDFPage(image: NSImage(contentsOf: image)!)!, at: 0)
precondition(doc.write(to: pdf))
let bytes = try Data(contentsOf: image)
for job in Job.allCases {
  if [.mp4, .mov, .small, .frame, .gif].contains(job) { continue }
  let urls =
    job == .merge
    ? [pdf, pdf]
    : job.accepts(pdf) && job != .zip ? [pdf] : job == .zip ? [pdf, image, txt] : [image]
  let files = try Export.run(
    job, urls: urls, dir: tmp,
    options: Options(masks: [CGRect(x: 0, y: 0, width: 0.5, height: 0.5)]))
  let out = files.first!
  let size = try out.resourceValues(forKeys: [.fileSizeKey]).fileSize!
  print(job.rawValue, size)
  precondition(size > 0 && out != image)
  if job == .merge { precondition(PDFDocument(url: out)?.pageCount == 2) }
  if job == .zip {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
    p.arguments = ["-tq", out.path]
    try p.run()
    p.waitUntilExit()
    precondition(p.terminationStatus == 0)
  }
  if job == .clean {
    let src = CGImageSourceCreateWithURL(out as CFURL, nil)!
    let meta = CGImageSourceCopyPropertiesAtIndex(src, 0, nil)! as NSDictionary
    precondition(
      meta[kCGImagePropertyGPSDictionary] == nil && meta[kCGImagePropertyExifDictionary] == nil)
  }
}
let after = try Data(contentsOf: image)
precondition(bytes == after)

let shelf = Shelf()
shelf.add([image, pdf, txt, image])
precondition(shelf.files.count == 3)
shelf.selection = [image]
precondition(shelf.chosen == [image])
shelf.remove(shelf.files)
precondition(shelf.files.isEmpty && fm.fileExists(atPath: image.path))
// Keep unrelated files, including those added while the export runs.
shelf.add([image, pdf])
shelf.selection = [image]
let inputs = shelf.chosen
shelf.add([txt])
shelf.busy = true
shelf.finishExport(.failure(CocoaError(.fileWriteUnknown)), inputs: inputs)
precondition(!shelf.busy && shelf.files == [image, pdf, txt])
shelf.selection = [image]
let converted = try Export.run(.jpg, urls: inputs, dir: tmp)
shelf.tab = 2
shelf.finishExport(.success(converted), inputs: inputs)
precondition(shelf.files == [pdf, txt] && shelf.selection.isEmpty && shelf.tab == 0)
let remaining = shelf.chosen
let archive = try Export.run(.zip, urls: remaining, dir: tmp)
shelf.finishExport(.success(archive), inputs: remaining)
precondition(shelf.files.isEmpty && shelf.tab == 0)
precondition(([image,pdf,txt]+converted+archive).allSatisfy{fm.fileExists(atPath:$0.path)})
print("Export reset OK")
print("ToolBar OK")
if CommandLine.arguments.count > 2 {
  for job in [Job.mp4, .mov, .small, .frame, .gif] {
    let u = try Export.run(job, urls: [URL(fileURLWithPath: CommandLine.arguments[2])], dir: tmp)[0]
    let bytes = try Data(contentsOf: u)
    precondition(bytes.count > 0)
    if job == .gif {
      precondition(CGImageSourceGetCount(CGImageSourceCreateWithURL(u as CFURL, nil)!) > 1)
    }
    print(job.rawValue, bytes.count)
  }
}

let board = NSPasteboard.withUniqueName()
defer { board.releaseGlobally() }
board.setString("Prova", forType: .string)
shelf.paste(board)
precondition(shelf.text == "Prova" && shelf.tab == 1)
board.clearContents()
board.writeObjects([image as NSURL, pdf as NSURL])
shelf.paste(board)
precondition(shelf.files.count == 2 && shelf.tab == 0)
board.clearContents()
board.setData(bytes, forType: .png)
shelf.paste(board)
precondition(shelf.files.count == 3)
let pasted = shelf.files.last!
precondition(NSImage(contentsOf: pasted) != nil)
shelf.clearPastedImages()
precondition(!fm.fileExists(atPath: pasted.path))
print("Paste OK")
let done = DispatchSemaphore(value: 0)
Task.detached {
  defer { done.signal() }
  do {
    var previous: Int64 = 0
    for q in [0.2, 0.62, 0.95] {
      let opts = Options(quality: q)
      let estimate = try await Export.estimate([image, image], .shrink, opts)
      let output = try Export.run(.shrink, urls: [image, image], dir: tmp, options: opts)
      let actual = try output.reduce(Int64(0)) { try $0 + Int64(Data(contentsOf: $1).count) }
      print("JPEG", q, estimate.output, actual)
      precondition(estimate.output == actual && actual > previous)
      previous = actual
    }
    if CommandLine.arguments.count > 2 {
      let video = URL(fileURLWithPath: CommandLine.arguments[2])
      for level in [0.0, 1.0, 2.0] {
        let opts = Options(videoLevel: level)
        let estimate = try await Export.estimate([video], .small, opts)
        let output = try Export.run(.small, urls: [video], dir: tmp, options: opts)[0]
        print("MP4", level, estimate.output, try Data(contentsOf: output).count)
        precondition(estimate.output > 0)
      }
    }
  } catch { fatalError(error.localizedDescription) }
}
while done.wait(timeout: .now()) != .success {
  RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.03))
}
