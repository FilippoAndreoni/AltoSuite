import AppKit
import SwiftUI

extension Reading {
  var bounds: ClosedRange<Double>? {
    guard modelID == "MacBookPro17,1", fanCount == 1, minimum >= 1, minimum < limit, limit <= 20000,
      minimum.rounded(.up) < limit.rounded(.down)
    else { return nil }
    return minimum.rounded(.up)...limit.rounded(.down)
  }
  var healthy: Bool {
    let load = ProcessInfo.processInfo.thermalState
    return bounds != nil && rpm.isFinite && rpm >= 0 && hot.isFinite && hot > 0 && hot < 85
      && gpu.isFinite && gpu > 0 && gpu < 85
      && load != .critical && load != .serious && abs(time.timeIntervalSinceNow) < 9
  }
  var fanMode: String {
    mode == 1
      ? NSLocalizedString("Manuale", comment: "")
      : mode == 0
        ? NSLocalizedString("Automatica", comment: "")
        : NSLocalizedString("Non disponibile", comment: "")
  }
}

enum FanCommand {
  static var tool: String {
    Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/StatFan").path
  }
  static func script(speed: Int, token: UUID) -> String {
    let source = "'" + tool.replacingOccurrences(of: "'", with: "'\\''") + "'"
    let session = speed == 0 ? "auto" : token.uuidString
    return """
      set -eu
      umask 077
      export PATH=/usr/bin:/bin:/usr/sbin:/sbin
      d=$(/usr/bin/mktemp -d /private/var/root/StatBar.XXXXXXXX)
      bin="$d/StatFan"
      trap '/bin/rm -f "$bin"; /bin/rmdir "$d"' EXIT
      /bin/cp -PX \(source) "$bin"
      [ -f "$bin" ] && [ ! -L "$bin" ] || exit 1
      /bin/chmod 700 "$bin"
      actual=$(/usr/bin/shasum -a 256 "$bin" | /usr/bin/cut -d ' ' -f1)
      [ "$actual" = "\(fanDigest)" ] || exit 1
      /usr/bin/codesign --verify --strict "$bin"
      "$bin" \(session) \(getuid())
      """
  }
  static func run(_ script: String) -> String {
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
    p.arguments = [
      "-e",
      """
      on run argv
        with timeout of 720 seconds
          do shell script (item 1 of argv) with prompt (item 2 of argv) with administrator privileges
        end timeout
      end run
      """, script,
      NSLocalizedString("StatBar — Autorizza il controllo temporaneo della ventola.", comment: ""),
    ]
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return "ERROR" }
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    for code in [
      "RESTORE_FAILED", "STATFAN_SENSOR", "STATFAN_STOPPED", "STATFAN_MODE", "STATFAN_TARGET",
    ] where output.contains(code) { return code }
    if p.terminationStatus != 0 { return output.contains("-128") ? "CANCEL" : "ERROR" }
    return output.contains("RUNNING") ? "RUNNING" : "AUTO"
  }
}

final class FanSession: ObservableObject {
  @Published var speed = 0.0
  @Published var manual = false { didSet { if oldValue != manual { resized?() } } }
  var resized: (() -> Void)?
  private var lastChange = Date.distantPast
  var adjusting: Bool { pulse != nil && confirmed }
  func select(_ enabled: Bool, _ r: Reading) {
    if enabled {
      guard !busy, !manual, r.mode == 0, let range = r.bounds else { return }
      speed = r.rpm.isFinite ? min(range.upperBound, max(0, r.rpm.rounded())) : 0
      message = ""
      manual = true
    } else {
      manual = false
      if busy { stop() } else if r.mode == 1 { apply(r, automatic: true) } else { message = "" }
    }
  }
  static func snap(_ value: Double, _ range: ClosedRange<Double>) -> Double {
    value < range.lowerBound / 2 ? 0 : min(range.upperBound, max(range.lowerBound, value.rounded()))
  }
  func release(_ r: Reading) {
    guard manual, let bounds = r.bounds else { return }
    speed = Self.snap(speed, bounds)
    if speed == 0 {
      select(false, r)
      return
    }
    guard r.healthy else {
      stop()
      message = NSLocalizedString("Controlla temperature e sensori.", comment: "")
      return
    }
    if let file = pulse, confirmed {
      guard r.mode == 1 else {
        stop()
        return
      }
      let next = Int(speed)
      guard next != goal else { return }
      do {
        // Only the size encodes the requested RPM. Never send shell arguments from a file.
        try Data(count: next).write(to: file, options: .atomic)
        goal = next
        lastChange = Date()
        message = NSLocalizedString("Regolazione in corso…", comment: "")
      } catch { stop() }
    } else if !busy {
      apply(r)
    }
  }
  @Published var busy = false
  @Published var message = ""
  @Published var remaining = 0
  private var pulse: URL?
  private var started: Date?
  private var goal = 0
  private var cancelled = false
  private var confirmed = false
  private var unconfirmed: Date?
  private var automaticCheck: Date?
  var available: Bool { FileManager.default.isExecutableFile(atPath: FanCommand.tool) }
  func stop(_ text: String = NSLocalizedString("Ripristino automatico…", comment: "")) {
    guard let file = pulse else { return }
    pulse = nil
    manual = false
    cancelled = true
    message = text
    try? FileManager.default.removeItem(at: file)
  }
  func apply(_ r: Reading, automatic: Bool = false) {
    if busy {
      if automatic { stop() }
      return
    }
    guard modelID == "MacBookPro17,1" else { return }
    guard available else {
      message = NSLocalizedString("Componente StatFan non disponibile.", comment: "")
      return
    }
    let token = UUID()
    let target = automatic ? 0 : Int(speed.rounded())
    if !automatic {
      guard r.rpm != 0 || r.target == 0 else {
        message = NSLocalizedString(
          "Ventola in transizione. Riprova tra qualche secondo.", comment: "")
        return
      }
      guard r.mode == 0, r.healthy, r.bounds?.contains(Double(target)) == true else {
        message = NSLocalizedString("Controlla sensori, modalità e temperatura.", comment: "")
        return
      }
      let file = URL(fileURLWithPath: "/private/tmp/altobar-" + token.uuidString)
      do { try Data(count: target).write(to: file, options: .withoutOverwriting) } catch {
        message = NSLocalizedString("Sessione non disponibile.", comment: "")
        return
      }
      pulse = file
    }
    goal = target
    cancelled = false
    confirmed = false
    started = nil
    unconfirmed = nil
    automaticCheck = nil
    busy = true
    remaining = 0
    message = NSLocalizedString("Autorizza nella finestra di macOS…", comment: "")
    let command = FanCommand.script(speed: target, token: token)
    DispatchQueue.global(qos: .userInitiated).async {
      let result = FanCommand.run(command)
      DispatchQueue.main.async {
        if let file = self.pulse { try? FileManager.default.removeItem(at: file) }
        self.pulse = nil
        self.manual = false
        self.busy = false
        self.remaining = 0
        self.started = nil
        self.automaticCheck = Date()
        if result == "RESTORE_FAILED" {
          self.message = NSLocalizedString(
            "Ripristino non confermato. Seleziona Automatico.", comment: "")
          return
        }
        if result == "CANCEL" {
          self.message = NSLocalizedString("Autorizzazione annullata.", comment: "")
          return
        }
        switch result {
        case "STATFAN_STOPPED":
          self.message = NSLocalizedString("Ventola ferma. Regolazione interrotta.", comment: "")
        case "STATFAN_MODE":
          self.message = NSLocalizedString("Il Mac ha rifiutato la modalità manuale.", comment: "")
        case "STATFAN_TARGET":
          self.message = NSLocalizedString(
            "Il Mac non ha confermato i giri richiesti.", comment: "")
        case "STATFAN_SENSOR":
          self.message = NSLocalizedString(
            "Regolazione interrotta. Controlla sensori e temperatura.", comment: "")
        case "ERROR" where !self.cancelled:
          self.message = NSLocalizedString(
            "Regolazione non riuscita. Controlla la modalità.", comment: "")
        default: self.message = NSLocalizedString("Verifica modalità automatica…", comment: "")
        }
      }
    }
  }
  func check(_ r: Reading) {
    if let t = automaticCheck, r.time > t {
      if r.mode == 0 {
        if message == NSLocalizedString("Verifica modalità automatica…", comment: "") {
          message = NSLocalizedString("Gestione automatica confermata.", comment: "")
        }
        automaticCheck = nil
      } else if Date().timeIntervalSince(t) > 3 {
        message = NSLocalizedString("Auto non confermato. Seleziona Automatico.", comment: "")
        automaticCheck = nil
      }
    }
    guard let file = pulse else { return }
    guard r.healthy else {
      stop(NSLocalizedString("Ritorno in automatico per sicurezza…", comment: ""))
      return
    }
    if r.mode == 1 && r.rpm > 0 && abs(r.target - Double(goal)) < 3 {
      if !confirmed {
        started = Date()
        lastChange = Date()
        confirmed = true
      }
      let elapsed = Date().timeIntervalSince(started ?? Date())
      remaining = max(0, 600 - Int(elapsed))
      if elapsed >= 600 || (Date().timeIntervalSince(lastChange) > 15 && r.rpm < 0.7 * Double(goal))
      {
        stop()
        return
      }
      message = String(
        format: NSLocalizedString("Manuale · %d rpm · %02d:%02d", comment: ""), goal,
        remaining / 60, remaining % 60)
    } else if confirmed {
      if r.mode != 1 || Date().timeIntervalSince(lastChange) > 7 {
        stop()
        return
      }
    } else if r.mode != 0 {
      if unconfirmed == nil { unconfirmed = Date() }
      if Date().timeIntervalSince(unconfirmed ?? Date()) > 6 {
        stop()
        return
      }
    }
    do {
      try FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
    } catch { stop() }
  }
}
struct RPMTrack: View {
  @ObservedObject var fan: FanSession
  let r: Reading
  let range: ClosedRange<Double>
  var body: some View {
    GeometryReader { geo in
      let width = max(1, geo.size.width - 18)
      let x = width * min(1, max(0, fan.speed / range.upperBound))
      ZStack(alignment: .leading) {
        Capsule().fill(.primary.opacity(0.16)).frame(height: 5)
        Capsule().fill(hues[2]).frame(width: x + 9, height: 5)
        Circle().fill(.white).frame(width: 18, height: 18).shadow(
          color: .black.opacity(0.35), radius: 3, y: 1
        ).offset(x: x)
      }.frame(height: 28).contentShape(Rectangle())
        .gesture(
          DragGesture(minimumDistance: 0).onChanged { event in
            fan.speed = FanSession.snap((event.location.x - 9) / width * range.upperBound, range)
          }.onEnded { event in
            fan.speed = FanSession.snap((event.location.x - 9) / width * range.upperBound, range)
            fan.release(r)
          })
    }.frame(height: 28)
      .accessibilityElement().accessibilityLabel(NSLocalizedString("Velocità ventola", comment: ""))
      .accessibilityValue(
        number(fan.speed) + NSLocalizedString(" giri al minuto", comment: "")
      )
      .accessibilityAdjustableAction { direction in
        fan.speed =
          direction == .increment
          ? min(range.upperBound, max(range.lowerBound, fan.speed + 100))
          : (fan.speed <= range.lowerBound ? 0 : max(range.lowerBound, fan.speed - 100))
        fan.release(r)
      }
  }
}
struct FanControls: View {
  @ObservedObject var fan: FanSession
  var r: Reading
  var body: some View {
    if modelID == "MacBookPro17,1" && r.bounds != nil {
      ManualFanControls(fan: fan, r: r)
    } else {
      Text(NSLocalizedString("Solo monitoraggio · regolazione gestita da macOS", comment: "")).font(
        .caption
      ).foregroundStyle(
        .secondary)
    }
  }
}
struct ManualFanControls: View {
  @ObservedObject var fan: FanSession
  var r: Reading
  var body: some View {
    let external = !fan.busy && r.mode == 1 && !fan.manual
    let range = r.bounds ?? 1...2
    VStack(alignment: .leading, spacing: 9) {
      Picker(
        NSLocalizedString("Modalità", comment: ""),
        selection: Binding(get: { fan.manual || external }, set: { fan.select($0, r) })
      ) {
        Text(NSLocalizedString("Automatico", comment: "")).tag(false)
        Text(NSLocalizedString("Manuale", comment: "")).tag(true).disabled(
          !fan.available || r.bounds == nil)
      }.pickerStyle(.segmented).labelsHidden()
      if fan.manual {
        HStack {
          Text(NSLocalizedString("Velocità", comment: "")).foregroundStyle(.secondary)
          Spacer()
          Text(number(fan.speed) + " rpm").foregroundStyle(hues[2]).bold()
        }
        HStack(spacing: 10) {
          Text("0")
          RPMTrack(fan: fan, r: r, range: range).disabled(
            !r.healthy || (fan.busy && !fan.adjusting))
          Text(number(range.upperBound))
        }.font(.caption)
      }
      Text(
        !fan.available
          ? NSLocalizedString("Reinstalla StatBar per ripristinare StatFan.", comment: "")
          : external
            ? NSLocalizedString(
              "Controllo esterno · scegli Automatico per ripristinare macOS.", comment: "")
            : fan.manual && !r.healthy
              ? NSLocalizedString(
                "Regolazione sospesa · controlla temperature e sensori.", comment: "")
              : !fan.message.isEmpty
                ? fan.message
                : fan.manual
                  ? NSLocalizedString("Sperimentale · 0 = auto · Minimo ", comment: "")
                    + number(range.lowerBound)
                    + NSLocalizedString(" rpm · Durata 10 min", comment: "")
                  : NSLocalizedString("Gestita da macOS", comment: "")
      )
      .font(.caption).foregroundStyle(.secondary).lineLimit(2).fixedSize(
        horizontal: false, vertical: true)
    }
  }
}
