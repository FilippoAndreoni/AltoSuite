import Foundation

typealias J = [String: Any]
let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(
  "Library/Application Support/TokenBar Beta")
if let obj = try? JSONSerialization.jsonObject(with: FileHandle.standardInput.readDataToEndOfFile())
  as? J
{
  let limits = obj["rate_limits"] as? J ?? [:]
  var out: J = ["time": Date().timeIntervalSince1970]
  var line = [String]()
  for (key, name) in [("five_hour", "5h"), ("seven_day", "7g")] {
    if let row = limits[key] as? J, let pct = row["used_percentage"] as? Double,
      let end = row["resets_at"] as? Double
    {
      out[key] = ["used": pct, "end": end]
      line.append("\(name) · \(Int(pct))%")
    }
  }
  if !line.isEmpty {
    try? JSONSerialization.data(withJSONObject: out).write(
      to: dir.appendingPathComponent("limits.json"), options: .atomic)
    print("Claude   utilizzato   " + line.joined(separator: "   "))
  } else {
    print("Claude Code")
  }
}
