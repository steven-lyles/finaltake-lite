import Foundation

/// The one short line under the Final Take image when the result is only partly improved.
enum PartialResultMessage {
  /// Returns the message for the counts in `FinalTakeOutput`, or nil for a complete result.
  /// If both kinds of problem exist, the "faces not improved" message wins (spec, Final Take).
  static func text(improvedFaceCount: Int, unimprovedFaceCount: Int, missingPersonCount: Int) -> String? {
    if unimprovedFaceCount > 0 {
      let total = improvedFaceCount + unimprovedFaceCount
      return String(localized: "Improved \(improvedFaceCount) of \(total) faces. The others didn't have a better match.")
    }
    if missingPersonCount > 0 {
      return String(localized: "Someone in your group isn't in this picture.")
    }
    return nil
  }
}
