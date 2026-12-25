import SwiftUI

var meter = Meter()
let a = NetCount(down: 250, up: 300, valid: 1)
let b = NetCount(down: 300, up: 400, valid: 1)
precondition(meter.record("en0", 1, a) == nil)
let f = meter.record("en0", 3, b)!
precondition(f.0 == Flow(down: 50, up: 100) && f.1 == Flow(down: 25, up: 50))
precondition(meter.record("en0", 4, a) == nil)
precondition(meter.record("en2", 5, b) == nil)
precondition(meter.record("en2", 500, b) == nil)
var t = Ledger()
let today = Date()
for day in (-39)...0 {
  t.add(Flow(down: 1, up: 2), at: Calendar.current.date(byAdding: .day, value: day, to: today)!)
}
precondition(t.sum(1).total == 3 && t.sum(7).total == 21 && t.sum(30).total == 90)
precondition(
  pingResult("time=1.500 ms\ntime=2.500 ms") == "2" + (Locale.current.decimalSeparator ?? ".")
    + "0 ms")
precondition(
  speedResult(#"{"dl_throughput":45000000,"ul_throughput":15000000}"#) == Flow(down: 45, up: 15))
let header = ",bytes_in,bytes_out,\n"
func sample(_ text: String, _ time: Double) -> NetworkSnapshot {
  NetworkSnapshot.parse(header + text, time: time, key: { ProcessKey($0, 1) })!
}
let before = sample("Demo.7,10000,300,\nDemo.8,80,40,\n", 1)
let after = sample("Demo.7,10010,305,\nDemo.8,100,46,\n", 16)
let demo = AppIdentity(name: "Demo", bundle: "demo")
let rows = after.changes(since: before) { _, _ in demo }
precondition(rows.count == 1 && rows.first?.flow == Flow(down: 30, up: 11))
precondition(after.changes(since: after).isEmpty)
precondition(sample("Demo.7,4,0,", 19).changes(since: after).isEmpty)
precondition(sample("Demo.7,30000,450,", 86).changes(since: after).isEmpty)
precondition(NetworkSnapshot.parse("error", time: 5) == nil)
var history = AppLedger()
for day in (-39)...0 {
  history.add(rows, at: Calendar.current.date(byAdding: .day, value: day, to: today)!)
}
let restored = try JSONDecoder().decode(AppLedger.self, from: JSONEncoder().encode(history))
precondition(restored.days.count == 30)
for period in [1, 7, 30] {
  precondition(restored.sum(period, now: today).first?.flow.total == 41 * Double(period))
}
print("NetBar OK")
