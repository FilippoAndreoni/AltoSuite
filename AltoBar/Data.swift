import AppKit
import ServiceManagement
import SwiftUI

let labels = ["CPU", "RAM", "Ventola", "CPU °C"]
let symbols = ["cpu", "memorychip", "fanblades", "thermometer.medium"]
let hues = [
  Color(red: 0.08, green: 0.64, blue: 0.59), Color(red: 0.92, green: 0.46, blue: 0.27),
  Color(red: 0.08, green: 0.64, blue: 0.59), Color(red: 0.92, green: 0.46, blue: 0.27),
]
let totalRAM = Double(ProcessInfo.processInfo.physicalMemory) / 1_073_741_824
let defaults = UserDefaults.standard
func number(_ d: Double, _ decimals: Int = 0) -> String {
  guard d.isFinite else { return "—" }
  return String(format: "%.*f", decimals, d).replacingOccurrences(of: ".", with: ",")
}
func degrees(_ t: Double) -> String { t.isFinite ? number(t, 1) + " °C" : "—" }
struct Reading {
  var time = Date()
  var minimum = Double.nan, mode = Double.nan, target = Double.nan, fanCount = Double.nan
  var cpu = Double.nan, ram = Double.nan, rpm = Double.nan, limit = Double.nan, temp = Double.nan
  var gpu = Double.nan, hot = Double.nan, batt = Double.nan, wifi = Double.nan
  var used = Double.nan, wired = Double.nan, compressed = Double.nan, swap = Double.nan
  var pressure: Int32 = 0, cores = [Double]()
  var values: [Double] { [cpu, ram, rpm, temp] }
  func value(_ i: Int) -> String {
    let v = values[i]
    return v.isFinite ? number(v) + ["%", "%", "", "°"][i] : "—"
  }
  var pressureText: String { [1: "Normale", 2: "Elevata", 4: "Critica"][Int(pressure)] ?? "—" }
  var fanText: String { rpm.isFinite ? (rpm < 1 ? "Ferma" : "In rotazione") : "Non disponibile" }
}
final class Sampler {
  var port: io_connect_t = 0
  var maxRPM = Double.nan
  func read() -> Reading {
    if port == 0 { port = openSensors() }
    if !maxRPM.isFinite { maxRPM = sensor(port, "F0Mx") }
    let m = metrics()
    #if arch(x86_64)
      func values(_ keys: [String]) -> [Double] {
        keys.map { sensor(port, $0) }.filter { $0.isFinite && $0 > 0 && $0 < 130 }
      }
      let coresTemp = values((1...9).map { "TC\($0)C" })
      let temps =
        coresTemp.isEmpty ? Array(values(["TC0D", "TC0H", "TC0P", "TCXC"]).prefix(1)) : coresTemp
      let t = Temperature(
        cpu: temps.isEmpty ? .nan : temps.reduce(0, +) / Double(temps.count),
        gpu: values(["TG0D", "TG0P"]).first ?? .nan, hot: temps.max() ?? .nan)
    #else
      let t = readTemperatures()
    #endif
    var r = Reading()
    if m.count > 0 { r.cpu = m.cpu }
    if m.used > 0 {
      r.used = m.used
      r.ram = min(100, 100 * m.used / totalRAM)
    }
    r.wired = m.wired
    r.swap = m.swap
    r.compressed = m.compressed
    r.pressure = m.pressure
    var cores = m.cores
    r.cores = withUnsafeBytes(of: &cores) {
      Array($0.bindMemory(to: Double.self).prefix(Int(m.count)))
    }
    let rpm = sensor(port, "F0Ac")
    if rpm >= 0 && rpm < 20000 { r.rpm = rpm }
    r.limit = maxRPM
    r.minimum = sensor(port, "F0Mn")
    r.fanCount = sensor(port, "FNum")
    r.mode = sensor(port, "F0md")
    if !r.mode.isFinite { r.mode = sensor(port, "F0Md") }
    r.target = sensor(port, "F0Tg")
    r.temp = t.cpu
    r.gpu = t.gpu
    r.hot = t.hot
    r.batt = sensor(port, "TB1T")
    r.wifi = sensor(port, "TW0P")
    if !rpm.isFinite && r.fanCount != 0 && port != 0 {
      IOServiceClose(port)
      port = 0
    }
    return r
  }
}
final class StateModel: ObservableObject {
  let fan = FanSession()
  @Published var live = Reading()
  @Published var history = [Reading]()
  @Published var selected = 0
  @Published var screen = 0
  @Published var login = false
  @Published var error = ""
  @Published var visible = (0..<4).map {
    defaults.object(forKey: "show\($0)") as? Bool ?? ($0 != 3)
  }
  @Published var interval = defaults.integer(forKey: "interval")
  @Published var style = defaults.integer(forKey: "style")
  @Published var colors = defaults.bool(forKey: "color")
  var action: (String) -> Void = { _ in }
  func push(_ r: Reading) {
    live = r
    fan.check(r)
    history.removeAll { r.time.timeIntervalSince($0.time) > 60 }
    history.append(r)
  }
  func change(_ i: Int) {
    if visible[i] && visible.filter({ $0 }).count == 1 { return }
    visible[i].toggle()
    defaults.set(visible[i], forKey: "show\(i)")
    action("draw")
  }
}

func machineString(_ name: String) -> String {
  var n = 0
  guard sysctlbyname(name, nil, &n, nil, 0) == 0, n > 0 else { return "" }
  var bytes = [CChar](repeating: 0, count: n)
  guard sysctlbyname(name, &bytes, &n, nil, 0) == 0 else { return "" }
  return String(cString: bytes)
}
let chipName = machineString("machdep.cpu.brand_string")
let modelID = machineString("hw.model")

#if arch(x86_64)
  let processorBadge = "Intel"
  let processorTitle =
    chipName.contains("Xeon")
    ? "Intel Xeon"
    : (["i3", "i5", "i7", "i9"].first(where: { chipName.contains($0 + "-") }).map {
      "Intel Core " + $0
    } ?? "Intel")
  let memoryTitle = "Memoria"
  let sensorTitle = "Sensori SMC"
  let hotTitle = "Picco sensori"
#else
  let processorTitle = chipName.isEmpty ? "Apple Silicon" : chipName
  let processorBadge = processorTitle.replacingOccurrences(of: "Apple ", with: "")
  let memoryTitle = "Memoria unificata"
  let sensorTitle = "Media dei sensori"
  let hotTitle = "Core più caldo"
#endif
