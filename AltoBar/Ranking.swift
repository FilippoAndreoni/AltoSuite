import SwiftUI

struct ResourceRow: Identifiable {
  let id: AppIdentity
  let value: Double
}

struct ProcessSampler {
  struct Sample {
    let identity: AppIdentity
    let time: UInt64
    let bytes: UInt64
  }
  var previous = [ProcessKey: Sample]()
  var timestamp = 0.0
  mutating func read(memory: Bool) -> [ResourceRow] {
    let count = proc_listallpids(nil, 0)
    guard count > 0 else { return [] }
    var pids = [Int32](repeating: 0, count: Int(count) + 128)
    let size = Int32(pids.count * MemoryLayout<Int32>.stride)
    let n = proc_listallpids(&pids, size)
    guard n > 0 else { return [] }
    var current = [ProcessKey: Sample]()
    for pid in pids.prefix(Int(n)) where pid > 0 {
      var info = rusage_info_v2()
      guard usageForPID(pid, &info) == 0 else { continue }
      let key = ProcessKey(pid, info.ri_proc_start_abstime)
      let cpu = info.ri_user_time + info.ri_system_time
      let bytes = info.ri_phys_footprint
      if !memory && previous[key] == nil {
        current[key] = Sample(identity: AppIdentity(name: "", bundle: nil), time: cpu, bytes: bytes)
        continue
      }
      let old = previous[key]?.identity
      let app = old.flatMap { $0.name.isEmpty ? nil : $0 } ?? AppIdentity.identify(pid)
      current[key] = Sample(identity: app, time: cpu, bytes: bytes)
    }
    return rank(
      current, now: ProcessInfo.processInfo.systemUptime, memory: memory,
      cores: ProcessInfo.processInfo.activeProcessorCount)
  }
  mutating func rank(_ current: [ProcessKey: Sample], now: Double, memory: Bool, cores: Int)
    -> [ResourceRow]
  {
    defer {
      previous = current
      timestamp = now
    }
    let capacity = (now - timestamp) * 1e9 * Double(cores)
    var totals = [AppIdentity: Double]()
    for (key, sample) in current {
      if memory {
        totals[sample.identity, default: 0] += Double(sample.bytes)
      } else if let old = previous[key], sample.time > old.time, capacity > 0 {
        totals[sample.identity, default: 0] += Double(sample.time - old.time) * 100 / capacity
      }
    }
    return totals.filter { $0.value > 0 }.map { ResourceRow(id: $0.key, value: $0.value) }.sorted {
      $0.value == $1.value ? $0.id.name < $1.id.name : $0.value > $1.value
    }
  }
}

struct ResourceList: View {
  let memory: Bool
  @State private var rows: [ResourceRow]?
  func label(_ value: Double) -> String {
    if !memory { return value < 0.05 ? "<0,1%" : number(value, 1) + "%" }
    if value >= 1_073_741_824 { return number(value / 1_073_741_824, 2) + " GB" }
    return value < 1_048_576 ? "<1 MB" : number(value / 1_048_576) + " MB"
  }
  var body: some View {
    Group {
      if let rows, let first = rows.first {
        ScrollView {
          LazyVStack(spacing: 4) {
            ForEach(rows) { row in
              HStack(spacing: 8) {
                ProcessLabel(app: row.id)
                Spacer(minLength: 0)
                GeometryReader { g in
                  Capsule().fill(brand.opacity(0.14)).overlay(alignment: .leading) {
                    Capsule().fill(brand).frame(width: g.size.width * row.value / first.value)
                  }
                }.frame(width: 76, height: 5)
                Text(label(row.value)).monospacedDigit().frame(width: 70, alignment: .trailing)
              }.font(.callout).frame(height: 18)
            }
          }.padding(.trailing, 6)
        }.help(
          memory
            ? NSLocalizedString("Memoria occupata per app", comment: "")
            : NSLocalizedString("Percentuale della capacità totale del Mac", comment: ""))
      } else {
        Text(
          rows == nil
            ? NSLocalizedString("Misurazione…", comment: "")
            : NSLocalizedString("Nessun dato disponibile", comment: "")
        ).foregroundStyle(.secondary)
      }
    }.frame(height: 106).task(id: memory) {
      rows = nil
      var sampler = ProcessSampler()
      var warm = !memory
      while !Task.isCancelled {
        let copy = sampler
        let ram = memory
        let result = await Task.detached(priority: .utility) {
          var next = copy
          let values = autoreleasepool { next.read(memory: ram) }
          return (next, values)
        }.value
        if Task.isCancelled { return }
        sampler = result.0
        if !warm { rows = result.1 }
        try? await Task.sleep(for: .milliseconds(warm ? 850 : 5000))
        warm = false
      }
    }
  }
}
