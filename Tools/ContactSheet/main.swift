import SwiftUI

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let base = URL(fileURLWithPath: CommandLine.arguments[1]).standardizedFileURL
let builds = CommandLine.arguments[2]
try FileManager.default.createDirectory(
  at: base.appendingPathComponent("MenuBar"), withIntermediateDirectories: true)
let names = ["StatBar", "TokenBar", "ClipBar", "NetBar", "ToolBar"]
let headings = ["Estesa", "Media", "Solo icona"]
let data: [MenuFace] = [
  .token([("CX", "52%"), ("CL", "49%")]), .clip(12, 3, paused: false),
  .net("12,4 MB/s", "2,1 MB/s"), .tool(4, selection: 2, busy: false),
]
let symbols = ["cpu", "memorychip", "fanblades", "thermometer.medium"]
func face(_ i: Int, _ j: Int) -> NSImage {
  let style = MenuStyle.allCases[j]
  return i == 0
    ? statImage(
      [0, 1, 2, 3], ["18%", "64%", "1637", "46°"], symbols, style.rawValue, false, .systemRed)
    : data[i - 1].image(style)
}
let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
let button = item.button!
button.imagePosition = .imageOnly
button.appearance = NSAppearance(named: .darkAqua)
func snap(_ v: NSView, _ url: URL) -> NSImage {
  v.layoutSubtreeIfNeeded()
  let rep = v.bitmapImageRepForCachingDisplay(in: v.bounds)!
  v.cacheDisplay(in: v.bounds, to: rep)
  let bytes = rep.representation(using: .png, properties: [:])!
  try! bytes.write(to: url)
  let img = NSImage(data: bytes)!
  img.size = v.bounds.size
  return img
}
var shots = [[NSImage]]()
for i in 0..<5 {
  var row = [NSImage]()
  for j in 0..<3 {
    button.image = face(i, j)
    RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.09))
    print(names[i], j, button.bounds, button.image!.size)
    row.append(
      snap(button, base.appendingPathComponent("MenuBar/" + names[i] + "-" + headings[j] + ".png")))
  }
  precondition(row[0].size.width > row[1].size.width && row[1].size.width > row[2].size.width)
  shots.append(row)
}
precondition(shots.allSatisfy { $0[2].size.width == 36 })
for rate in [
  "0 B/s", "1 b/s", "999 B/s", "1,0 kB/s", "99,9 MB/s", "100,0 MB/s", "1000 GB/s", "9,8 Tb/s",
  "Offline",
] {
  button.image = MenuFace.net(rate, "0 B/s", online: rate != "Offline").image(.medium)
  RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.07))
  precondition(button.bounds.width == shots[3][1].size.width)
  print("NetBar", rate, button.bounds.width)
}
NSStatusBar.system.removeStatusItem(item)
let tints: [Color] = [
  Color(red: 1, green: 0.34, blue: 0.37), .orange, .yellow, .green,
  Color(red: 0.72, green: 0.48, blue: 1),
]
let widths: [CGFloat] = [268, 211, 137]
let details = [
  "Sistema", "Quote utilizzate", "Appunti e deposito", "Download e upload", "File e selezione",
]
struct Sheet: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack(alignment: .center) {
        VStack(alignment: .leading, spacing: 5) {
          Text("AltoSuite").font(.system(size: 14, weight: .semibold)).foregroundStyle(
            .white.opacity(0.65))
          Text("Barra dei menu").font(.system(size: 30, weight: .bold))
        }
        Spacer()
        HStack(spacing: 6) {
          Text("⌘").font(.system(size: 16, weight: .medium)).frame(width: 28, height: 26)
            .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 6))
          Image(systemName: "arrow.left.and.right")
          Text("Trascina per riordinare").font(.system(size: 12, weight: .medium))
        }.foregroundStyle(.white.opacity(0.8))
      }.padding(.bottom, 26)
      HStack(spacing: 10) {
        Text("APP").font(.system(size: 11, weight: .bold)).tracking(1.25).foregroundStyle(
          .white.opacity(0.55)
        ).frame(width: 177, alignment: .leading)
        ForEach(0..<3, id: \.self) { j in
          Text(headings[j]).font(.system(size: 14, weight: .semibold)).frame(width: widths[j])
        }
      }.padding(.bottom, 11)
      ForEach(0..<5, id: \.self) { i in
        HStack(spacing: 10) {
          HStack(spacing: 11) {
            Image(
              nsImage: NSWorkspace.shared.icon(
                forFile: URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
                  .appendingPathComponent(builds + "/" + names[i] + ".app").path)
            ).resizable().frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 3) {
              Text(names[i]).font(.system(size: 16, weight: .semibold))
              Text(details[i]).font(.system(size: 11)).foregroundStyle(.white.opacity(0.60))
            }
          }.frame(width: 177, alignment: .leading)
          ForEach(0..<3, id: \.self) { j in
            let img = shots[i][j]
            VStack(spacing: 6) {
              Image(nsImage: img).frame(width: img.size.width, height: 22)
              Text("\(Int(img.size.width)) pt").font(
                .system(size: 10, weight: .medium, design: .monospaced)
              ).foregroundStyle(.white.opacity(0.57))
            }.frame(width: widths[j], height: 65)
              .background(
                LinearGradient(
                  colors: [tints[i].opacity(0.103), .white.opacity(0.036)], startPoint: .topLeading,
                  endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 11)
              )
              .overlay(
                RoundedRectangle(cornerRadius: 11).stroke(.white.opacity(0.065), lineWidth: 1))
          }
        }.padding(.bottom, 9)
      }
      Divider().padding(.top, 10).padding(.bottom, 14)
      HStack {
        Text("Dati di esempio · Tutte le viste alla stessa scala")
        Spacer()
        Text("Larghezza in punti, margini di macOS inclusi")
      }.font(.system(size: 11, weight: .medium)).foregroundStyle(.white.opacity(0.63))
    }.padding(30).background(Color(red: 0.068, green: 0.076, blue: 0.095)).foregroundStyle(.white)
  }
}
let view = NSHostingView(rootView: Sheet().environment(\.colorScheme, .dark))
view.setFrameSize(view.fittingSize)
let _ = snap(view, base.appendingPathComponent("AltoSuite-15.png"))
