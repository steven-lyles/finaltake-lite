import FinalTakeCore
import Foundation

/// What the app does when the engine finishes, fails or is cancelled (spec, Outcomes and messages).
nonisolated enum GenerationOutcome: Equatable {
  /// The photo was improved: open Final Take.
  case showFinalTake
  /// Show this text in an alert with one OK button. Home keeps its photos. `markingPhoto` is the id of a photo
  /// Home marks as the best one, if the alert is about it.
  case showAlert(String, markingPhoto: String? = nil)
  /// Go back to Home without an alert.
  case returnHome

  /// The single place that turns the engine's result into a decision, so every row can be tested
  /// without running the engine.
  static func resolve(_ result: Result<FinalTakeOutput, FinalTakeError>) -> GenerationOutcome {
    switch result {
    case .success(let output):
      return resolve(output)
    case .failure(let error):
      return resolve(error)
    }
  }

  private static func resolve(_ output: FinalTakeOutput) -> GenerationOutcome {
    switch output.outcome {
    case .improved:
      return .showFinalTake
    case .alreadyBest:
      // The alert points at the photo Home marks with a star.
      return .showAlert(
        String(localized: "Good news: everyone already looks their best in one of these photos. It's marked with a star. There's nothing to fix."),
        markingPhoto: output.baseImageID
      )
    case .couldNotImprove:
      return .showAlert(String(localized: "We couldn't improve these photos. Try a few more shots taken close together."))
    }
  }

  private static func resolve(_ error: FinalTakeError) -> GenerationOutcome {
    switch error {
    case .cancelled:
      return .returnHome
    case .notEnoughImages(let minimum):
      return .showAlert(String(localized: "Add at least \(minimum) photos to create a Final Take."))
    case .tooManyImages(let maximum):
      return .showAlert(String(localized: "Use up to \(maximum) photos."))
    case .noFacesDetected:
      return .showAlert(String(localized: "We couldn't find any faces in these photos."))
    case .scenesDoNotMatch:
      return .showAlert(String(localized: "These don't look like photos of the same group. Try photos taken together."))
    case .imageLoadFailed:
      return .showAlert(String(localized: "One of your photos couldn't be loaded. Check your connection or remove it, then try again."))
    case .internalFailure:
      return .showAlert(String(localized: "Something went wrong creating your Final Take. Please try again."))
    }
  }
}
