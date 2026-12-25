import SwiftUI

let brand = Color.red
func number(_ d: Double, _ n: Int = 0) -> String { String(d) }
var sampler = ProcessSampler()
let app = AppIdentity(name: "Demo", bundle: "demo")
let one = ProcessKey(1, 1)
let two = ProcessKey(2, 1)
func sample(_ n: UInt64) -> ProcessSampler.Sample { .init(identity: app, time: n, bytes: 1024) }
let initial = sampler.rank([one: sample(0), two: sample(0)], now: 1, memory: true, cores: 4)
precondition(initial.count == 1 && initial[0].value == 2048)
let next = sampler.rank(
  [one: sample(500_000_000), two: sample(500_000_000)], now: 2, memory: false, cores: 4)
precondition(next.count == 1 && next[0].value == 25)
precondition(
  sampler.rank([ProcessKey(1, 3): sample(800_000_000)], now: 3, memory: false, cores: 4).isEmpty)
var live = ProcessSampler()
let ram = live.read(memory: true)
precondition(!ram.isEmpty && ram.allSatisfy { $0.value > 0 })
Thread.sleep(forTimeInterval: 0.6)
let cpu = live.read(memory: false)
precondition(!cpu.isEmpty && cpu.allSatisfy { $0.value > 0 })
print("StatBar OK", ram.count, cpu.count)
