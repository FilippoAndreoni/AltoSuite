import AppKit
import IOKit
import SwiftUI

typealias Fields = [String: Any]
func decimal(_ n: Double, _ digits: Int = 1) -> String {
  String(format: "%.*f", digits, n).replacingOccurrences(
    of: ".", with: Locale.current.decimalSeparator ?? ".")
}
func timeLabel(_ minutes: Int?) -> String? {
  guard let m = minutes, m > 0, m < 1440 else { return nil }
  if m < 60 { return "\(m) min" }
  return "\(m/60) h" + (m % 60 == 0 ? "" : " \(m%60) min")
}
struct Charge {
  var level: Int?, cycles: Int?, adapter: Int?, temperature: Double?, battery: Double?,
    system: Double?, voltage: Double?, minutes: Int?
  var external = false, full = false, charging = false
  var state: String {
    if level == nil { return NSLocalizedString("Batteria non disponibile", comment: "") }
    if charging { return NSLocalizedString("In carica", comment: "") }
    if external {
      return full || level == 100
        ? NSLocalizedString("Carica completa", comment: "")
        : NSLocalizedString("Alimentazione esterna", comment: "")
    }
    return NSLocalizedString("A batteria", comment: "")
  }
  var estimate: String {
    if level == nil { return NSLocalizedString("Nessuna lettura", comment: "") }
    if external && !charging {
      return full || level == 100
        ? NSLocalizedString("Alimentatore collegato", comment: "")
        : NSLocalizedString("Ricarica in pausa", comment: "")
    }
    guard let text = timeLabel(minutes) else {
      return NSLocalizedString("Stima non disponibile", comment: "")
    }
    return text
      + (charging
        ? NSLocalizedString(" alla carica", comment: "")
        : NSLocalizedString(" rimanenti", comment: ""))
  }
  var watts: Double? { system ?? battery.map { abs($0) } }
  var loadLabel: String {
    system != nil
      ? NSLocalizedString("Consumo Mac", comment: "")
      : NSLocalizedString("Potenza batteria", comment: "")
  }
  init(_ x: Fields = [:]) {
    func n(_ k: String) -> Int? { (x[k] as? NSNumber)?.intValue }
    if let c = n("CurrentCapacity"), let max = n("MaxCapacity"), max > 0, c >= 0, c <= max {
      level = Int((Double(c) * 100 / Double(max)).rounded())
    }
    cycles = n("CycleCount")
    external = x["ExternalConnected"] as? Bool ?? false
    full = x["FullyCharged"] as? Bool ?? false
    charging = x["IsCharging"] as? Bool ?? false
    minutes = n(charging ? "AvgTimeToFull" : "AvgTimeToEmpty") ?? n("TimeRemaining")
    if let t = n("Temperature"), t > 0, t < 10000 { temperature = Double(t) / 100 }
    if let v = n("Voltage"), v > 0, v < 40000 {
      voltage = Double(v) / 1000
      if let a = n("InstantAmperage") ?? n("Amperage") {
        let ma = Int32(truncatingIfNeeded: a)
        if ma > -30000 && ma < 30000 { battery = Double(v) * Double(ma) / 1e6 }
      }
    }
    if external, let w = (x["AdapterDetails"] as? Fields)?["Watts"] as? Int, w > 0 { adapter = w }
    if let telemetry = x["PowerTelemetryData"] as? Fields,
      let load = telemetry["SystemLoad"] as? NSNumber, load.doubleValue > 0,
      load.doubleValue < 500000
    {
      system = load.doubleValue / 1000
    }
  }
  static func read() -> Charge {
    let service = IOServiceGetMatchingService(
      kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
    guard service != 0 else { return Charge() }
    defer { IOObjectRelease(service) }
    var fields: Unmanaged<CFMutableDictionary>?
    guard
      IORegistryEntryCreateCFProperties(service, &fields, kCFAllocatorDefault, 0) == KERN_SUCCESS,
      let data = fields?.takeRetainedValue() as? Fields
    else { return Charge() }
    return Charge(data)
  }
}
struct Health {
  var maximum: String?, condition: String?
  static func load() -> Self {
    let p = Process()
    let pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: "/usr/sbin/system_profiler")
    p.arguments = ["SPPowerDataType", "-json", "-timeout", "10"]
    p.standardOutput = pipe
    p.standardError = FileHandle.nullDevice
    do { try p.run() } catch { return Self() }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    guard let json = try? JSONSerialization.jsonObject(with: data) as? Fields,
      let rows = json["SPPowerDataType"] as? [Fields],
      let info = rows.compactMap({ $0["sppower_battery_health_info"] as? Fields }).first
    else { return Self() }
    let raw = info["sppower_battery_health"] as? String
    return Self(
      maximum: info["sppower_battery_health_maximum_capacity"] as? String,
      condition: raw == "Good" || raw == "Normal" ? NSLocalizedString("Normale", comment: "") : raw)
  }
}
final class Power: ObservableObject {
  @Published var live = Charge()
  @Published var health = Health()
  @Published var points = [(Date, Double)]()
  @Published var now = Date()
  @Published var checking = false
  @Published var tab = 0
  var onChange: () -> Void = {}
  var lastCheck = Date.distantPast
  func sample(_ force: Bool = false) {
    let date = Date()
    let reading = Charge.read()
    if reading.system == nil && live.system != nil || reading.system != nil && live.system == nil {
      points = []
    }
    live = reading
    now = date
    points.removeAll { date.timeIntervalSince($0.0) > 300 }
    if let w = reading.watts { points.append((date, w)) }
    onChange()
    if !checking && (force || date.timeIntervalSince(lastCheck) > 1800) {
      checking = true
      lastCheck = date
      DispatchQueue.global(qos: .utility).async {
        let info = Health.load()
        DispatchQueue.main.async {
          self.health = info
          self.checking = false
        }
      }
    }
  }
}
