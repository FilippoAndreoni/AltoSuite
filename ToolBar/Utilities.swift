import CoreImage.CIFilterBuiltins
import SwiftUI

struct Utilities: View {
  @ObservedObject var m: Shelf
  @Binding var section: Int
  @Binding var text: String
  @Binding var color: String
  @State private var note = ""
  @State private var value = "1"
  @State private var unit = 0
  @State private var reverse = false
  let units: [(String, String, Double, Double)] = [
    ("km", "mi", 0.621371192, 0), ("cm", "in", 1 / 2.54, 0), ("kg", "lb", 2.20462262, 0),
    ("°C", "°F", 1.8, 32), ("MB", "MiB", 1e6 / 1_048_576, 0), ("L", "gal US", 0.264172052, 0),
  ]
  func copy(_ string: String) {
    let pb = NSPasteboard.general
    pb.clearContents()
    note =
      pb.setString(string, forType: .string)
      ? NSLocalizedString("Copiato", comment: "")
      : NSLocalizedString("Copia non riuscita", comment: "")
  }
  func json() {
    do {
      let data = try JSONSerialization.jsonObject(with: Data(text.utf8), options: .fragmentsAllowed)
      text = String(
        decoding: try JSONSerialization.data(
          withJSONObject: data,
          options: [.fragmentsAllowed, .prettyPrinted, .sortedKeys, .withoutEscapingSlashes]),
        as: UTF8.self)
      note = ""
    } catch { note = NSLocalizedString("JSON non valido", comment: "") }
  }
  var qr: NSImage? {
    guard !text.isEmpty, text.utf8.count <= 2000 else { return nil }
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(text.utf8)
    guard let code = filter.outputImage else { return nil }
    let bg = CIImage(color: .white).cropped(to: code.extent.insetBy(dx: -4, dy: -4))
    let img = code.composited(over: bg).transformed(by: CGAffineTransform(scaleX: 8, y: 8))
    guard let cg = CIContext().createCGImage(img, from: img.extent) else { return nil }
    return NSImage(cgImage: cg, size: .zero)
  }
  var body: some View {
    Picker(NSLocalizedString("Utilità", comment: ""), selection: $section) {
      Text(NSLocalizedString("Testo", comment: "")).tag(0)
      Text("QR").tag(1)
      Text(NSLocalizedString("Colori", comment: "")).tag(2)
      Text(NSLocalizedString("Unità", comment: "")).tag(3)
    }.pickerStyle(.segmented).labelsHidden().onChange(of: section) { _, _ in note = "" }
    if section < 2 {
      HStack {
        Text(
          String(
            format: NSLocalizedString("%@ parole · %@ caratteri", comment: ""),
            "\(text.split(whereSeparator:{$0.isWhitespace}).count)", "\(text.count)")
        ).font(.caption).foregroundStyle(.secondary)
        Spacer()
        Button(NSLocalizedString("Svuota", comment: "")) {
          text = ""
          note = ""
        }
      }
      TextEditor(text: $text).font(.system(.body, design: .monospaced)).scrollContentBackground(
        .hidden
      ).frame(height: section == 0 ? 150 : 70).card(9)
      if section == 0 {
        HStack {
          Button("ABC") { text = text.uppercased() }
          Button("abc") { text = text.lowercased() }
          Button(NSLocalizedString("Formatta JSON", comment: "")) { json() }
          Spacer()
          Button(NSLocalizedString("Copia", comment: "")) { copy(text) }
        }.disabled(text.isEmpty)
      } else if let code = qr {
        HStack {
          Image(nsImage: code).resizable().interpolation(.none).frame(width: 164, height: 164)
          Spacer()
          Button(NSLocalizedString("Copia QR", comment: "")) {
            let pb = NSPasteboard.general
            pb.clearContents()
            note =
              pb.writeObjects([code])
              ? NSLocalizedString("QR copiato", comment: "")
              : NSLocalizedString("Copia non riuscita", comment: "")
          }
        }
      } else {
        Text(
          text.isEmpty
            ? NSLocalizedString("Scrivi o incolla il contenuto del codice QR.", comment: "")
            : NSLocalizedString("Limite di 2.000 byte.", comment: "")
        ).foregroundStyle(.secondary)
      }
    } else if section == 2 {
      HStack {
        Button(NSLocalizedString("Campiona colore", comment: "")) {
          m.dialog = true
          NSColorSampler().show { c in
            m.dialog = false
            m.show()
            guard let c = c?.usingColorSpace(.sRGB) else { return }
            color = String(
              format: "#%02X%02X%02X", Int((255 * c.redComponent).rounded()),
              Int((255 * c.greenComponent).rounded()), Int((255 * c.blueComponent).rounded()))
            note = ""
          }
        }
        Spacer()
        Text(color).monospaced()
        Button(NSLocalizedString("Copia", comment: "")) { copy(color) }
      }.card()
    } else {
      converter
    }
    if !note.isEmpty { Text(note).font(.caption).foregroundStyle(.secondary) }
  }
  var converter: some View {
    let u = units[unit]
    return VStack(spacing: 14) {
      Picker(NSLocalizedString("Conversione", comment: ""), selection: $unit) {
        ForEach(units.indices, id: \.self) { i in Text(units[i].0 + " ↔ " + units[i].1).tag(i) }
      }
      HStack {
        TextField(NSLocalizedString("Valore", comment: ""), text: $value).frame(width: 82)
        Text(reverse ? u.1 : u.0)
        Button {
          reverse.toggle()
        } label: {
          Image(systemName: "arrow.left.arrow.right")
        }.help(NSLocalizedString("Inverti", comment: ""))
        Spacer()
        if let x = Double(value.replacingOccurrences(of: ",", with: ".")), x.isFinite {
          let result = reverse ? (x - u.3) / u.2 : x * u.2 + u.3
          let formatted = result.formatted(.number.precision(.fractionLength(0...6)))
          Text(formatted + " " + (reverse ? u.0 : u.1)).lineLimit(1).minimumScaleFactor(0.7)
          Button(NSLocalizedString("Copia", comment: "")) { copy(formatted) }
        } else {
          Text("—")
        }
      }
    }.card()
  }
}
