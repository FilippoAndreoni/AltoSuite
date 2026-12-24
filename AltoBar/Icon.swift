import AppKit

let app = NSApplication.shared
let folder = URL(fileURLWithPath: "AltoBar.iconset")
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
  for scale in [1, 2] {
    let n = size * scale
    let bitmap = NSBitmapImageRep(
      bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4,
      hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let c = NSGraphicsContext.current!.cgContext
    c.scaleBy(x: CGFloat(n) / 1024, y: CGFloat(n) / 1024)
    let path = NSBezierPath(
      roundedRect: NSRect(x: 82, y: 82, width: 860, height: 860), xRadius: 194, yRadius: 194)
    NSGradient(
      starting: NSColor(srgbRed: 0.055, green: 0.067, blue: 0.12, alpha: 1),
      ending: NSColor(srgbRed: 0.14, green: 0.21, blue: 0.28, alpha: 1))!.draw(in: path, angle: 80)
    NSColor.white.withAlphaComponent(0.15).setStroke()
    path.lineWidth = 7
    path.stroke()
    let heights = [150, 302, 522, 346, 180]
    for i in 0..<5 {
      let h = CGFloat(heights[i])
      let mark = NSBezierPath(
        roundedRect: NSRect(x: CGFloat(225 + i * 120), y: 512 - h / 2, width: 94, height: h),
        xRadius: 47, yRadius: 47)
      NSColor(
        srgbRed: 0.30 + 0.07 * Double(i), green: 0.92 - 0.045 * Double(i),
        blue: 0.81 + 0.045 * Double(i), alpha: 1
      ).setFill()
      mark.fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    let name = "icon_\(size)x\(size)" + (scale == 1 ? "" : "@2x") + ".png"
    try bitmap.representation(using: .png, properties: [:])!.write(
      to: folder.appendingPathComponent(name))
  }
}
