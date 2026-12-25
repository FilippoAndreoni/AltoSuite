import Foundation

// Compile with the same scan.h as the app and run on a disposable directory.
let folder = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
  .appendingPathComponent("TokenBar-test-" + UUID().uuidString)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: folder) }
let queue = DispatchQueue(label: "test.reader")
let changes = LogChanges()
changes.start([folder], queue: queue)
precondition(queue.sync { changes.take(force: false) } == nil)
precondition(queue.sync { changes.take(force: false) }?.isEmpty == true)
let log = folder.appendingPathComponent("test.jsonl")
let reader = Reader()
let now = ISO8601DateFormatter().string(from: Date())
func append(_ id: String) throws {
  let line =
    #"{"timestamp":"\#(now)","type":"assistant","message":{"id":"\#(id)","usage":{"input_tokens":10,"output_tokens":5}}}"#
    + "\n"
  let h = try FileHandle(forWritingTo: log)
  defer { try? h.close() }
  try h.seekToEnd()
  try h.write(contentsOf: Data(line.utf8))
}
try Data().write(to: log)
var incremental = 0
for id in ["first", "second", "second"] {
  try append(id)
  var found = false
  for _ in 0..<40 {
    Thread.sleep(forTimeInterval: 0.1)
    // Creation of the containing directory can trigger a full reconciliation.
    let paths = queue.sync { changes.take(force: false) }
    if paths?.contains(where: { URL(fileURLWithPath: $0).resolvingSymlinksInPath() == log }) ?? true
    {
      if paths != nil { incremental += 1 }
      found = true
      break
    }
  }
  precondition(found, "event missing")
  try reader.read(log, 1)
}
precondition(incremental >= 2)
let cursor = reader.positions[log]!.offset
let tail = try FileHandle(forWritingTo: log)
try tail.seekToEnd()
try tail.write(contentsOf: Data(repeating: 32, count: 2 * 1024 * 1024))
try reader.read(log, 1)
precondition(reader.positions[log]!.offset == cursor)
try tail.write(contentsOf: Data([10]))
try tail.close()
try reader.read(log, 1)
precondition(reader.positions[log]!.offset == cursor + 2 * 1024 * 1024 + 1)
precondition(reader.state.meters[1].today.total == 30)
precondition(queue.sync { changes.take(force: true) } == nil)
queue.sync { changes.retry() }
precondition(queue.sync { changes.take(force: false) } == nil)
print("Incremental logs, deduplication and recovery OK")
