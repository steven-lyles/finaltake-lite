import FinalTakeCore
import Foundation

// Runs the engine on one or more folders of photos and saves, for each folder:
//   <output folder>/<folder name>/final_take.png   the finished image
//   <output folder>/<folder name>/report.json      swap attempts, unfixed people, match distances
//
// Usage: finaltake-smoke <output folder> <photo folder> [<photo folder> ...]
//
// Compare two output folders with scripts/compare-smoke-output.sh.

/// Photo file extensions the tool reads. Everything else in a folder is ignored.
let photoExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "tif", "tiff"]

/// The photo files in `folder`, sorted by name so every run gives the engine the same order.
func photoFiles(in folder: URL) throws -> [URL] {
  let files = try FileManager.default.contentsOfDirectory(
    at: folder, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
  return files
    .filter { photoExtensions.contains($0.pathExtension.lowercased()) }
    .sorted { $0.lastPathComponent.lowercased() < $1.lastPathComponent.lowercased() }
}

/// Runs the engine on one folder and writes its image and report. Returns false if the engine threw.
func runSet(photoFolder: URL, outputFolder: URL) async throws -> Bool {
  let files = try photoFiles(in: photoFolder)
  let names = files.map(\.lastPathComponent)
  let setOutput = outputFolder.appendingPathComponent(photoFolder.lastPathComponent, isDirectory: true)
  try? FileManager.default.removeItem(at: setOutput)
  try FileManager.default.createDirectory(at: setOutput, withIntermediateDirectories: true)

  let report: SmokeReport
  let started = Date()
  do {
    let inputs = try files.map { try FinalTakeInput(id: $0.lastPathComponent, imageData: Data(contentsOf: $0)) }
    let output = try await FinalTakeEngine().generate(from: inputs) { _ in }
    try Annotator.writePNG(output.image, to: setOutput.appendingPathComponent("final_take.png"))
    report = SmokeReport(photos: names, output: output)
  } catch {
    report = SmokeReport(photos: names, error: error)
  }
  try report.jsonData().write(to: setOutput.appendingPathComponent("report.json"))

  let seconds = String(format: "%.1f", Date().timeIntervalSince(started))
  print("\(photoFolder.lastPathComponent): \(report.outcome ?? "error: \(report.error ?? "")") "
        + "(\(names.count) photos, \(report.swapAttempts?.count ?? 0) swap attempts, \(seconds) s)")
  return report.error == nil
}

let arguments = CommandLine.arguments.dropFirst()
guard arguments.count >= 2 else {
  print("Usage: finaltake-smoke <output folder> <photo folder> [<photo folder> ...]")
  exit(2)
}
let outputFolder = URL(fileURLWithPath: arguments[arguments.startIndex], isDirectory: true)
var allFinished = true
for path in arguments.dropFirst() {
  let finished = try await runSet(photoFolder: URL(fileURLWithPath: path, isDirectory: true),
                                  outputFolder: outputFolder)
  allFinished = allFinished && finished
}
exit(allFinished ? 0 : 1)
