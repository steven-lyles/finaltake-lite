import FinalTakeCore
import Foundation

/// Everything one run produced that a change to the engine could alter, other than the image.
///
/// Written as JSON with sorted keys and full number precision, so two runs of the same engine
/// on the same photos give byte-identical files.
struct SmokeReport: Codable {
  /// The photo file names, in the order they were given to the engine.
  var photos: [String]
  var outcome: String?
  var baseImageID: String?
  var improvedFaceCount: Int?
  var unimprovedFaceCount: Int?
  var missingPersonCount: Int?
  /// Every swap attempt, in order, rejected ones included.
  var swapAttempts: [SwapRecord]?
  /// People who still needed a fix after the swaps, or are not in the base photo.
  var unfixedPeople: [Unfixed]?
  /// Raw feature-print distance of every face match, smallest first.
  var matchDistances: [Double]?
  /// Set instead of the fields above when the engine threw.
  var error: String?

  /// A report for a run that finished.
  init(photos: [String], output: FinalTakeOutput) {
    self.photos = photos
    outcome = String(describing: output.outcome)
    baseImageID = output.baseImageID
    improvedFaceCount = output.improvedFaceCount
    unimprovedFaceCount = output.unimprovedFaceCount
    missingPersonCount = output.missingPersonCount
    swapAttempts = output.details?.attempts
    unfixedPeople = output.details?.unfixed
    matchDistances = output.matchDistances
  }

  /// A report for a run that threw. The error is part of what a change must not alter.
  init(photos: [String], error: Error) {
    self.photos = photos
    self.error = String(describing: error)
  }

  /// The JSON text, with sorted keys so the file is stable.
  func jsonData() throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    return try encoder.encode(self)
  }
}
