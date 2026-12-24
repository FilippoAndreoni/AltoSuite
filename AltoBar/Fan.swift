import AppKit
import SwiftUI

extension Reading {
  var bounds: ClosedRange<Double>? {
    guard modelID=="MacBookPro17,1",fanCount == 1, minimum >= 1, minimum < limit, limit <= 20000,
      minimum.rounded(.up) < limit.rounded(.down)
    else { return nil }
    return minimum.rounded(.up)...limit.rounded(.down)
  }
  var healthy: Bool {
    let load = ProcessInfo.processInfo.thermalState
    return bounds != nil && rpm.isFinite && hot.isFinite && hot < 85 && gpu.isFinite && gpu < 85
      && load != .critical && load != .serious && abs(time.timeIntervalSinceNow) < 9
  }
  var fanMode: String { mode == 1 ? "Manuale" : mode == 0 ? "Automatica" : "Non disponibile" }
}

enum FanCommand {
  static let tool = "/Applications/Stats.app/Contents/Resources/smc"
  static func script(speed: Int, token: UUID) -> String {
    // Only an integer and a generated UUID are interpolated. No user-provided paths.
    return """
      set -eu
      umask 077
      export PATH=/usr/bin:/bin:/usr/sbin:/sbin
      d=$(/usr/bin/mktemp -d /private/var/root/AltoBar.XXXXXXXX)
      bin="$d/smc"
      active=0
      restore() {
        "$bin" fan 0 -m 0 || :
        "$bin" reset || :
        "$bin" fans | /usr/bin/grep -qi 'Mode: automatic'
      }
      finish() {
        trap - EXIT INT TERM HUP
        if [ "$active" = 1 ]; then
          restore || restore || echo RESTORE_FAILED
        fi
        /bin/rm -f "$bin"
        /bin/rmdir "$d"
      }
      trap finish EXIT
      trap 'exit 1' INT TERM HUP
      /bin/cp -X \(tool) "$bin"
      /bin/chmod 700 "$bin"
      /usr/bin/codesign --verify --strict -R='anchor apple generic and identifier "smc" and certificate leaf[subject.OU] = "RP2S87B72W"' "$bin"
      "$bin" fans | /usr/bin/grep -Eq '^Number of fans: 1([.]0)?$'
      speed=\(speed)
      if [ "$speed" = 0 ]; then
        restore || restore || echo RESTORE_FAILED
        exit 0
      fi
      pulse=/private/tmp/altobar-\(token.uuidString)
      start=$(/bin/date +%s)
      alive() {
        [ -f "$pulse" ] || return 1
        now=$(/bin/date +%s)
        stamp=$(/usr/bin/stat -f %m "$pulse") || return 1
        [ "$now" -ge "$start" ] && [ "$now" -lt "$((start+600))" ] && [ "$stamp" -le "$now" ] && [ "$((now-stamp))" -lt 12 ]
      }
      alive || exit 1
      "$bin" fans | /usr/bin/grep -qi 'Mode: automatic'
      active=1
      "$bin" fan 0 -m 1
      alive || exit 1
      range=$("$bin" fans | /usr/bin/awk '/^Minimal speed:/{lo=$3} /^Maximum speed:/{hi=$3} END{if(lo>0 && hi>lo && hi<=20000) print int(lo),int(hi)}')
      set -- $range
      [ "$#" = 2 ] || exit 1
      lo=$1
      hi=$2
      set_speed() {
        speed=$(/usr/bin/stat -f %z "$pulse") || exit 1
        [ "$speed" -ge "$lo" ] && [ "$speed" -le "$hi" ] || exit 1
        "$bin" fan 0 -v "$speed"
        /bin/sleep 0.3
        "$bin" fans | /usr/bin/awk -v v="$speed" '/^Target speed:/{t=$3} /^Mode:/{m=$2} END{exit !(m=="forced" && t>v-3 && t<v+3)}'
      }
      set_speed
      echo RUNNING
      while alive; do
        requested=$(/usr/bin/stat -f %z "$pulse") || break
        if [ "$requested" != "$speed" ]; then set_speed; fi
        /bin/sleep 0.35
      done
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
          do shell script (item 1 of argv) with prompt "AltoBar — Autorizza il controllo temporaneo della ventola tramite Stats." with administrator privileges
        end timeout
      end run
      """, script,
    ]
    p.standardOutput = pipe
    p.standardError = pipe
    do { try p.run() } catch { return "ERROR" }
    let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
    p.waitUntilExit()
    if output.contains("RESTORE_FAILED") { return "RESTORE_FAILED" }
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
      message = "Controlla temperature e sensori."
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
        message = "Regolazione in corso…"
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
  func stop(_ text: String = "Ripristino automatico…") {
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
    guard modelID=="MacBookPro17,1" else{return}
    guard available else {
      message = "È necessario Stats in Applicazioni."
      return
    }
    let token = UUID()
    let target = automatic ? 0 : Int(speed.rounded())
    if !automatic {
      guard r.mode == 0, r.healthy, r.bounds?.contains(Double(target)) == true else {
        message = "Controlla sensori, modalità e temperatura."
        return
      }
      let file = URL(fileURLWithPath: "/private/tmp/altobar-" + token.uuidString)
      do { try Data(count: target).write(to: file, options: .withoutOverwriting) } catch {
        message = "Sessione non disponibile."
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
    message = "Autorizza nella finestra di macOS…"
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
          self.message = "Verifica il ripristino in Stats."
          return
        }
        if result == "CANCEL" {
          self.message = "Autorizzazione annullata."
          return
        }
        if self.cancelled {
          self.message = "Verifica modalità automatica…"
          return
        }
        self.message =
          result == "ERROR"
          ? "Comando non riuscito. Controlla Stats." : "Verifica modalità automatica…"
      }
    }
  }
  func check(_ r: Reading) {
    if let t = automaticCheck, r.time > t {
      if r.mode == 0 {
        if message.contains("Verifica") { message = "Gestione automatica confermata." }
        automaticCheck = nil
      } else if Date().timeIntervalSince(t) > 3 {
        message = "Auto non confermato. Ripristina da Stats."
        automaticCheck = nil
      }
    }
    guard let file = pulse else { return }
    guard r.healthy else {
      stop("Ritorno in automatico per sicurezza…")
      return
    }
    if r.mode == 1 && abs(r.target - Double(goal)) < 3 {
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
      message = String(format: "Manuale · %d rpm · %02d:%02d", goal, remaining / 60, remaining % 60)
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
        Capsule().fill(.white.opacity(0.16)).frame(height: 5)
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
      .accessibilityElement().accessibilityLabel("Velocità ventola").accessibilityValue(
        number(fan.speed) + " giri al minuto"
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
struct FanControls:View {
 @ObservedObject var fan:FanSession
 var r:Reading
 var body:some View {
  if modelID=="MacBookPro17,1" && r.bounds != nil {ManualFanControls(fan:fan,r:r)}
  else {Text("Solo monitoraggio · regolazione gestita da macOS").font(.caption).foregroundStyle(.secondary)}
 }
}
struct ManualFanControls: View {
  @ObservedObject var fan: FanSession
  var r: Reading
  var body: some View {
    let external = !fan.busy && r.mode == 1 && !fan.manual
    let range = r.bounds ?? 1...2
    VStack(alignment: .leading, spacing: 9) {
      HStack(spacing: 3) {
        ForEach([false, true], id: \.self) { manual in
          let selected = (fan.manual || external) == manual
          Button {
            fan.select(manual, r)
          } label: {
            Text(manual ? "Manuale" : "Automatico")
              .font(.system(size: 12, weight: .semibold)).foregroundStyle(
                selected ? .white : .white.opacity(0.72)
              )
              .frame(maxWidth: .infinity).frame(height: 27)
              .background(
                selected ? hues[2].opacity(0.30) : .clear, in: RoundedRectangle(cornerRadius: 8)
              )
              .contentShape(Rectangle())
          }.buttonStyle(.plain).disabled(
            manual && (fan.busy || !fan.available || r.bounds == nil || r.mode != 0))
        }
      }.padding(3).background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 11))
      if fan.manual {
        HStack {
          Text("Velocità").foregroundStyle(.secondary)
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
          ? "Installa Stats in Applicazioni."
          : external
            ? "Controllo esterno · scegli Automatico per ripristinare macOS."
            : fan.manual && !r.healthy
              ? "Regolazione sospesa · controlla temperature e sensori."
              : !fan.message.isEmpty
                ? fan.message
                : fan.manual
                  ? "0 = automatico · Minimo " + number(range.lowerBound) + " rpm · Durata 10 min"
                  : "macOS regola la ventola in base alla temperatura."
      )
      .font(.caption).foregroundStyle(.secondary).lineLimit(2).fixedSize(
        horizontal: false, vertical: true)
    }
  }
}
