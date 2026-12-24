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
precondition(pingResult("time=1.500 ms\ntime=2.500 ms") == "2,0 ms")
precondition(
  speedResult(#"{"dl_throughput":45000000,"ul_throughput":15000000}"#) == Flow(down: 45, up: 15))
let snapshot =
  ",bytes_in,bytes_out,\nDemo.7,10000,300,\n,bytes_in,bytes_out,\nDemo.7,10,5,\nDemo.8,20,6,\n"
let rows = AppTraffic.parse(snapshot)
precondition(rows.count == 1 && rows.first?.flow == Flow(down: 30, up: 11))
print("NetBar OK")
