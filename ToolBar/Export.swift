import AVFoundation
import PDFKit
import Quartz
import SwiftUI
import UniformTypeIdentifiers
import Vision

struct Options {
  var quality = 0.62
  var videoLevel = 1.0
  var preset: String {
    [
      AVAssetExportPresetLowQuality, AVAssetExportPresetMediumQuality,
      AVAssetExportPresetHighestQuality,
    ][min(2, max(0, Int(videoLevel.rounded())))]
  }
  var prefix = NSLocalizedString("File", comment: "")
  var pages = "1"
  var edge = 1600
  var masks = [CGRect]()
}
enum Job: String, CaseIterable {
  case merge = "Unisci PDF"
  case extract = "Estrai pagine"
  case split = "Dividi per pagina"
  case pdf = "Riduci PDF"
  case jpg = "JPEG"
  case png = "PNG"
  case heic = "HEIC"
  case webp = "WebP"
  case resize = "Ridimensiona"
  case shrink = "Comprimi foto"
  case clean = "Rimuovi EXIF e GPS"
  case mask = "Oscura aree"
  case ocr = "Estrai testo"
  case album = "Immagini in PDF"
  case mp4 = "Converti in MP4"
  case mov = "Converti in MOV"
  case small = "Comprimi video"
  case frame = "Fotogramma"
  case gif = "GIF animata"
  case zip = "Crea ZIP"
  case rename = "Rinomina copie"
  var icon: String {
    switch self {
    case .merge, .extract, .split, .pdf, .album: return "doc.richtext"
    case .ocr: return "text.viewfinder"
    case .mask, .clean: return "eye.slash"
    case .zip: return "doc.zipper"
    case .rename: return "pencil"
    case .mp4, .mov, .small, .frame, .gif: return "film"
    default: return "photo"
    }
  }
  func accepts(_ file: URL) -> Bool {
    if self == .zip { return true }
    guard (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true else {
      return false
    }
    if self == .rename { return true }
    guard let t = UTType(filenameExtension: file.pathExtension) else { return false }
    switch self {
    case .merge, .extract, .split, .pdf: return t.conforms(to: .pdf)
    case .mp4, .mov, .small, .frame, .gif: return t.conforms(to: .movie)
    default: return t.conforms(to: .image) && !t.conforms(to: .gif)
    }
  }
  func available(_ urls: [URL]) -> Bool {
    !urls.isEmpty && (self != .merge || urls.count > 1)
      && (![Job.mask, .extract].contains(self) || urls.count == 1) && urls.allSatisfy(accepts)
  }
}
enum Export {
  static let fm = FileManager.default
  // Only process a new PNG created by ImageIO. Keep pixel data and transparency.
  static func stripAncillary(_ out: URL) throws {
    let bytes = try Data(contentsOf: out)
    var cleaned = Data(bytes.prefix(8))
    var offset = 8
    while offset + 12 <= bytes.count {
      let length = bytes[offset..<offset + 4].reduce(0) { $0 * 256 + Int($1) }
      let end = offset + length + 12
      guard end <= bytes.count else { throw CocoaError(.fileReadCorruptFile) }
      let chunk = String(decoding: bytes[offset + 4..<offset + 8], as: UTF8.self)
      if ["IHDR", "IDAT", "IEND", "PLTE", "tRNS", "sRGB", "gAMA", "cHRM"].contains(chunk) {
        cleaned.append(bytes[offset..<end])
      }
      offset = end
    }
    guard let src = CGImageSourceCreateWithData(cleaned as CFData, nil),
      CGImageSourceCreateImageAtIndex(src, 0, nil) != nil
    else { throw CocoaError(.fileReadCorruptFile) }
    try cleaned.write(to: out, options: .atomic)
  }
  static func free(_ dir: URL, _ name: String) -> URL {
    let original = dir.appendingPathComponent(name)
    var target = original
    var i = 2
    while fm.fileExists(atPath: target.path)
      || (try? fm.destinationOfSymbolicLink(atPath: target.path)) != nil
    {
      let suffix = original.pathExtension.isEmpty ? "" : "." + original.pathExtension
      target = dir.appendingPathComponent(
        original.deletingPathExtension().lastPathComponent + " \(i)" + suffix)
      i += 1
    }
    return target
  }
  static func run(_ job: Job, urls: [URL], dir: URL, options: Options = Options()) throws -> [URL] {
    guard job.available(urls),
      urls.allSatisfy({ $0.isFileURL && job.accepts($0) && fm.fileExists(atPath: $0.path) })
    else { throw CocoaError(.fileReadNoSuchFile) }
    let tmp = fm.temporaryDirectory.appendingPathComponent("ToolBar-" + UUID().uuidString)
    try fm.createDirectory(
      at: tmp, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
    defer { try? fm.removeItem(at: tmp) }
    var staged = [URL]()
    if [.merge, .extract, .split, .album].contains(job) {
      let result = PDFDocument()
      func save(_ doc: PDFDocument, _ filename: String) throws {
        let out = free(tmp, filename + ".pdf")
        guard doc.pageCount > 0, doc.write(to: out),
          PDFDocument(url: out)?.pageCount == doc.pageCount
        else { throw CocoaError(.fileWriteUnknown) }
        staged.append(out)
      }
      for u in urls {
        if job == .album {
          guard let img = NSImage(contentsOf: u), let page = PDFPage(image: img) else {
            throw CocoaError(.fileReadCorruptFile)
          }
          result.insert(page, at: result.pageCount)
          continue
        }
        guard let doc = PDFDocument(url: u), !doc.isEncrypted, doc.pageCount > 0 else {
          throw CocoaError(.fileReadCorruptFile)
        }
        var indices = Array(1...doc.pageCount)
        if job == .extract {
          indices = []
          for group in options.pages.replacingOccurrences(of: " ", with: "").components(
            separatedBy: ",")
          {
            let pair = group.components(separatedBy: "-")
            guard pair.count <= 2, let a = Int(pair[0]), let b = Int(pair.last!), a >= 1, b >= a,
              b <= doc.pageCount
            else {
              throw NSError(
                domain: "ToolBar", code: 1,
                userInfo: [
                  NSLocalizedDescriptionKey:
                    String(
                      format: NSLocalizedString(
                        "Indica pagine da 1 a %@, ad esempio 1,3-5.", comment: ""),
                      "\(doc.pageCount)")
                ])
            }
            indices.append(contentsOf: a...b)
          }
        }
        for i in indices {
          guard let page = doc.page(at: i - 1)?.copy() as? PDFPage else {
            throw CocoaError(.fileReadCorruptFile)
          }
          if job == .split {
            let single = PDFDocument()
            single.insert(page, at: 0)
            try save(
              single, u.deletingPathExtension().lastPathComponent + String(format: " %03d", i))
          } else {
            result.insert(page, at: result.pageCount)
          }
        }
      }
      if job != .split {
        try save(
          result,
          job == .extract
            ? NSLocalizedString("Pagine", comment: "") : NSLocalizedString("Raccolta", comment: ""))
      }
    } else if job == .rename {
      let prefix = options.prefix.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !prefix.isEmpty, !prefix.contains("/"), !prefix.contains(":"), !prefix.hasPrefix(".")
      else { throw CocoaError(.fileWriteInvalidFileName) }
      for (i, u) in urls.enumerated() {
        let out = free(
          tmp,
          prefix + String(format: "-%03d", i + 1)
            + (u.pathExtension.isEmpty ? "" : "." + u.pathExtension))
        try fm.copyItem(at: u, to: out)
        staged.append(out)
      }
    } else if [.mp4, .mov, .small, .gif, .frame].contains(job) {
      for url in urls { staged.append(try video(job, url, tmp, options)) }
    } else if job == .zip {

      let folder = tmp.appendingPathComponent("Files")
      try fm.createDirectory(at: folder, withIntermediateDirectories: false)
      for url in urls {
        let path = url.resolvingSymlinksInPath().standardizedFileURL.path
        guard path != "/", !tmp.resolvingSymlinksInPath().path.hasPrefix(path + "/") else {
          throw CocoaError(.fileWriteInvalidFileName)
        }
        try fm.copyItem(at: url, to: free(folder, url.lastPathComponent))
      }
      let label = urls.count == 1 ? urls[0].deletingPathExtension().lastPathComponent : "ToolBar"
      let out = tmp.appendingPathComponent(label + ".zip")
      let p = Process()
      p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
      p.arguments = ["-c", "-k", "--sequesterRsrc", folder.path, out.path]
      p.standardError = FileHandle.nullDevice
      try p.run()
      p.waitUntilExit()
      guard p.terminationStatus == 0 else { throw CocoaError(.fileWriteUnknown) }
      staged.append(out)
    } else {
      for url in urls {
        let name = url.deletingPathExtension().lastPathComponent
        if job == .pdf {
          guard let pdf = PDFDocument(url: url), !pdf.isEncrypted, pdf.pageCount > 0,
            let filter = QuartzFilter(
              url: URL(fileURLWithPath: "/System/Library/Filters/Reduce File Size.qfilter"))
          else { throw CocoaError(.fileReadCorruptFile) }
          let out = free(tmp, name + NSLocalizedString(" ridotto.pdf", comment: ""))
          guard
            pdf.write(
              to: out,
              withOptions: [
                PDFDocumentWriteOption(rawValue: "QuartzFilter"): filter,
                .saveImagesAsJPEGOption: true, .optimizeImagesForScreenOption: true,
              ]),
            PDFDocument(url: out)?.pageCount == pdf.pageCount
          else { throw CocoaError(.fileWriteUnknown) }
          staged.append(out)
        } else {
          let suffix: [Job: String] = [
            .jpg: ".jpg", .heic: ".heic", .clean: NSLocalizedString(" pulito.png", comment: ""),
            .shrink: NSLocalizedString(" compresso.jpg", comment: ""),
            .resize: NSLocalizedString(" ridotto.png", comment: ""), .ocr: ".txt", .webp: ".webp",
            .mask: NSLocalizedString(" oscurato.png", comment: ""),
          ]
          let out = free(tmp, name + (suffix[job] ?? ".png"))
          try autoreleasepool {
            let image = try readImage(url, job, options)
            if job == .shrink {
              try jpeg(image, options.quality).write(to: out)
              return
            }
            if job == .webp {
              try webp(image, out)
              return
            }
            if job == .ocr {
              let request = VNRecognizeTextRequest()
              request.recognitionLevel = .accurate
              request.recognitionLanguages = ["it-IT", "en-US"]
              try VNImageRequestHandler(cgImage: image).perform([request])
              let text =
                request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(
                  separator: "\n") ?? ""
              guard !text.isEmpty else {
                throw NSError(
                  domain: "ToolBar", code: 2,
                  userInfo: [
                    NSLocalizedDescriptionKey: NSLocalizedString(
                      "Nessun testo riconosciuto", comment: "")
                  ])
              }
              try text.write(to: out, atomically: true, encoding: .utf8)
              return
            }
            guard
              let dest = CGImageDestinationCreateWithURL(
                out as CFURL,
                (job == .heic
                  ? UTType.heic : (job == .jpg) ? UTType.jpeg : UTType.png)
                  .identifier as CFString, 1,
                nil)
            else { throw CocoaError(.fileReadCorruptFile) }
            var pixels = image
            if job == .clean || job == .mask {
              guard let space = CGColorSpace(name: CGColorSpace.sRGB),
                let canvas = CGContext(
                  data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                  bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
              else { throw CocoaError(.fileWriteUnknown) }
              canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
              if job == .mask {
                guard !options.masks.isEmpty else { throw CocoaError(.fileWriteUnknown) }
                canvas.setFillColor(CGColor(gray: 0, alpha: 1))
                for rect in options.masks {
                  let a = CGFloat(image.width)
                  let b = CGFloat(image.height)
                  canvas.fill(
                    CGRect(
                      x: rect.minX * a, y: (1 - rect.maxY) * b, width: rect.width * a,
                      height: rect.height * b
                    ).integral)
                }
              }
              guard let converted = canvas.makeImage() else { throw CocoaError(.fileWriteUnknown) }
              pixels = converted
            }
            CGImageDestinationAddImage(
              dest, pixels,
              [kCGImageDestinationLossyCompressionQuality: 0.9]
                as CFDictionary)
            guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
            if job == .clean || job == .mask { try stripAncillary(out) }
          }
          staged.append(out)
        }
      }
    }
    var outputs = [URL]()
    for url in staged {
      let out = free(dir, url.lastPathComponent)
      try fm.moveItem(at: url, to: out)
      outputs.append(out)
    }
    return outputs
  }
}
extension Export {
  static func video(_ job: Job, _ url: URL, _ tmp: URL, _ options: Options) throws -> URL {
    let asset = AVURLAsset(url: url)
    let ext: [Job: String] = [.mp4: "mp4", .mov: "mov", .small: "mp4", .gif: "gif", .frame: "png"]
    let out = free(tmp, url.deletingPathExtension().lastPathComponent + "." + ext[job]!)
    if job == .gif || job == .frame {
      let g = AVAssetImageGenerator(asset: asset)
      g.appliesPreferredTrackTransform = true
      let duration = asset.duration.seconds
      guard duration.isFinite, duration > 0 else { throw CocoaError(.fileReadCorruptFile) }
      if job == .gif { g.maximumSize = CGSize(width: 480, height: 480) }
      let count = job == .gif ? max(1, Int(min(5, duration) * 8)) : 1
      let type: UTType = job == .gif ? .gif : .png
      guard
        let dest = CGImageDestinationCreateWithURL(
          out as CFURL, type.identifier as CFString, count, nil)
      else { throw CocoaError(.fileWriteUnknown) }
      if job == .gif {
        CGImageDestinationSetProperties(
          dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
      }
      for i in 0..<count {
        try autoreleasepool {
          let time = CMTime(
            seconds: job == .gif ? Double(i) / 8 : duration / 2, preferredTimescale: 600)
          let frame = try g.copyCGImage(at: time, actualTime: nil)
          CGImageDestinationAddImage(
            dest, frame,
            job == .gif
              ? [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: 0.125]]
                as CFDictionary : nil)
        }
      }
      guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
    } else {
      guard
        let session = AVAssetExportSession(
          asset: asset,
          presetName: job == .small
            ? options.preset : AVAssetExportPresetHighestQuality)
      else { throw CocoaError(.fileReadUnsupportedScheme) }
      let format: AVFileType = job == .mov ? .mov : .mp4
      guard session.supportedFileTypes.contains(format) else { throw CocoaError(.fileWriteUnknown) }
      session.outputFileType = format
      session.outputURL = out
      let done = DispatchSemaphore(value: 0)
      session.exportAsynchronously { done.signal() }
      done.wait()
      guard session.status == .completed else {
        throw session.error ?? CocoaError(.fileWriteUnknown)
      }
    }
    return out
  }
  static func webp(_ img: CGImage, _ out: URL) throws {
    let bytes = img.width * 4
    guard
      let context = CGContext(
        data: nil, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: bytes,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
      let ptr = context.data?.assumingMemoryBound(to: UInt8.self)
    else { throw CocoaError(.fileWriteUnknown) }
    context.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
    for i in stride(from: 0, to: bytes * img.height, by: 4)
    where ptr[i + 3] != 255 && ptr[i + 3] != 0 {
      for j in i...i + 2 { ptr[j] = UInt8(clamping: Int(ptr[j]) * 255 / Int(ptr[i + 3])) }
    }
    var output: UnsafeMutablePointer<UInt8>?
    let n = WebPEncodeRGBA(ptr, Int32(img.width), Int32(img.height), Int32(bytes), 85, &output)
    guard let output, n > 0 else { throw CocoaError(.fileWriteUnknown) }
    defer { WebPFree(output) }
    try Data(bytes: output, count: n).write(to: out)
  }
}

extension Export {
  static func readImage(_ url: URL, _ job: Job, _ options: Options) throws -> CGImage {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      CGImageSourceGetCount(source) == 1,
      let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
      let w = props[kCGImagePropertyPixelWidth as String] as? Int,
      let h = props[kCGImagePropertyPixelHeight as String] as? Int, w > 0, h > 0,
      w <= 80_000_000 / h
    else { throw CocoaError(.fileReadCorruptFile) }
    let opts =
      [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceThumbnailMaxPixelSize: job == .resize
          ? min(max(w, h), max(options.edge, 1)) : max(w, h),
      ] as CFDictionary
    guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, opts) else {
      throw CocoaError(.fileReadCorruptFile)
    }

    return image
  }
  static func jpeg(_ image: CGImage, _ quality: Double) throws -> Data {
    let data = NSMutableData()
    guard
      let dest = CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil)
    else { throw CocoaError(.fileWriteUnknown) }
    CGImageDestinationAddImage(
      dest, image, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
    guard CGImageDestinationFinalize(dest) else { throw CocoaError(.fileWriteUnknown) }
    return data as Data
  }
  static func estimate(_ urls: [URL], _ job: Job, _ options: Options) async throws -> (
    original: Int64, output: Int64
  ) {
    var original: Int64 = 0
    var output: Int64 = 0
    for url in urls {
      try Task.checkCancellation()
      guard let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize else {
        throw CocoaError(.fileReadUnknown)
      }
      original += Int64(size)
      if job == .shrink {
        output += try autoreleasepool {
          let image = try readImage(url, job, options)
          try Task.checkCancellation()
          return Int64(try jpeg(image, options.quality).count)
        }
      } else {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        guard duration.isFinite, duration > 0 else { throw CocoaError(.fileReadCorruptFile) }
        let positions: [Double] = duration <= 15 ? [0] : [0.17, 0.5, 0.83]
        let sampleLength = min(duration, 2.0)
        let folder = fm.temporaryDirectory.appendingPathComponent(
          "ToolBar-estimate-" + UUID().uuidString)
        try fm.createDirectory(
          at: folder, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? fm.removeItem(at: folder) }
        var total: Int64 = 0
        var overhead: Int64 = 0
        for position in positions {
          try Task.checkCancellation()
          let out = folder.appendingPathComponent(UUID().uuidString + ".mp4")
          guard let session = AVAssetExportSession(asset: asset, presetName: options.preset),
            session.supportedFileTypes.contains(.mp4)
          else { throw CocoaError(.fileReadUnknown) }
          if positions.count > 1 {
            let start = CMTime(
              seconds: duration * position - sampleLength / 2, preferredTimescale: 600)
            session.timeRange = CMTimeRange(
              start: start, duration: CMTime(seconds: sampleLength, preferredTimescale: 600))
          }
          if #available(macOS 15, *) {
            try await session.export(to: out, as: .mp4)
          } else {
            session.outputURL = out
            session.outputFileType = .mp4
            await session.export()
            guard session.status == .completed else { throw CocoaError(.fileWriteUnknown) }
          }
          guard let size = try out.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > 0 else {
            throw CocoaError(.fileReadUnknown)
          }
          total += Int64(size)
          // A single MP4 has one container, even when we measure three independent clips.
          if positions.count > 1 {
            let tracks = try await AVURLAsset(url: out).load(.tracks)
            var payload: Int64 = 0
            for track in tracks { payload += try await track.load(.totalSampleDataLength) }
            if payload > 0 { overhead += max(0, Int64(size) - payload) }
          }
        }
        let scaled =
          positions.count == 1
          ? Double(total)
          : Double(total - overhead) * duration / (Double(positions.count) * sampleLength) + Double(
            overhead) / Double(positions.count)
        guard scaled < Double(Int64.max - output) else { throw CocoaError(.fileReadCorruptFile) }
        output += Int64(scaled.rounded())
      }
    }
    return (original, output)
  }
}
