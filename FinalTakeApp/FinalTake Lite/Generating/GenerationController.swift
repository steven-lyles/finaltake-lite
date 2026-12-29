import FinalTakeCore
import Observation
import os
import UIKit

/// Runs one generation at a time and tells the screens what to show: the overlay, an alert or Final Take.
@Observable
final class GenerationController {
  /// True while the progress overlay is on screen.
  private(set) var showsOverlay = false
  /// Progress from 0 to 1. It never goes backwards.
  private(set) var progress = 0.0
  /// The result being shown on the Final Take screen, if any.
  private(set) var take: FinalTakeOutput?
  /// The text of the alert to show, if any.
  private(set) var alertMessage: String?
  /// The photo Home marks with a star after an "already best" result.
  private(set) var bestPhotoID: String?
  /// The running work. After Cancel it stays until the engine has actually stopped.
  private var task: Task<Void, Never>?
  #if DEBUG
  /// Speed and memory of the current run, logged when it ends (Milestone 5).
  @ObservationIgnored private var measurement: RunMeasurement?
  /// Each photo's place on Home (1 is the top left), so the log can name photos the way the user sees them.
  @ObservationIgnored private var photoNumbers: [String: Int] = [:]
  #endif

  /// True from Generate until the work has stopped, even after Cancel hid the overlay.
  var isBusy: Bool { task != nil }

  /// Starts generating from `photos`. Does nothing while a run is still going.
  func start(photos: [SelectedPhoto], library: any PhotoLibraryProviding) {
    guard task == nil else { return }
    progress = 0
    bestPhotoID = nil
    showsOverlay = true
    #if DEBUG
    measurement = RunMeasurement(photoCount: photos.count)
    photoNumbers = Dictionary(uniqueKeysWithValues: photos.enumerated().map { ($1.id, $0 + 1) })
    #endif
    // Keep the screen on: generation can take a while without the user touching anything.
    UIApplication.shared.isIdleTimerDisabled = true
    let report: @Sendable (Double) -> Void = { [weak self] value in
      Task { @MainActor in self?.advance(to: value) }
    }
    task = Task {
      let result = await GenerationRunner.run(photos: photos, library: library, progress: report)
      finish(with: result)
    }
  }

  /// Hides the overlay at once. The engine stops at its next photo or swap, and its result is dropped.
  func cancel() {
    showsOverlay = false
    task?.cancel()
  }

  /// OK on an alert.
  func dismissAlert() {
    alertMessage = nil
  }

  /// Removes the star, because the set of photos has changed.
  func clearBestPhotoMark() {
    bestPhotoID = nil
  }

  /// Start over on Final Take: the image is discarded and Home shows the same photos.
  func startOver() {
    take = nil
  }

  /// Waits until the running work has stopped. For tests.
  func waitUntilFinished() async {
    await task?.value
  }

  private func advance(to value: Double) {
    progress = max(progress, value)
  }

  private func finish(with result: Result<FinalTakeOutput, FinalTakeError>) {
    task = nil
    UIApplication.shared.isIdleTimerDisabled = false
    logDebugDetails(of: result)
    // The user cancelled: whatever the engine returned is not wanted.
    guard showsOverlay else { return }
    show(result)
  }

  /// Hides the overlay and shows what the result calls for.
  func show(_ result: Result<FinalTakeOutput, FinalTakeError>) {
    showsOverlay = false
    switch GenerationOutcome.resolve(result) {
    case .showFinalTake:
      if case .success(let output) = result { take = output }
    case .showAlert(let message, let markedPhotoID):
      alertMessage = message
      bestPhotoID = markedPhotoID
    case .returnHome:
      break
    }
  }

  /// Debug builds log the engine's measurements after each run. They are needed to set
  /// `Thresholds.maxAppearanceDistance` in Milestone 5 (spec, Calibration). The engine's `details.note`
  /// is for logs only and never reaches the screen.
  private func logDebugDetails(of result: Result<FinalTakeOutput, FinalTakeError>) {
    #if DEBUG
    let log = Logger(subsystem: "FinalTakeLite", category: "generation")
    if let summary = measurement?.summary() { log.debug("run \(summary)") }
    measurement = nil
    switch result {
    case .success(let output):
      let distances = output.matchDistances.map { String(format: "%.3f", $0) }.joined(separator: ", ")
      log.debug("""
        outcome=\(String(describing: output.outcome)) base=\(output.baseImageID) \
        improved=\(output.improvedFaceCount) unimproved=\(output.unimprovedFaceCount) \
        missing=\(output.missingPersonCount) matchDistances=[\(distances)]
        """)
      logMatches(of: output, to: log)
      logSwapAttempts(of: output, to: log)
    case .failure(let error):
      log.debug("failed: \(String(describing: error))")
    }
    #endif
  }

  /// One line per person: the photos they were found in, as places on Home, with the distance of each match.
  /// The first photo has no distance. Large distances show which photos were paired and may be strangers.
  private func logMatches(of output: FinalTakeOutput, to log: Logger) {
    var order: [String] = []
    var entries: [String: [String]] = [:]
    for match in output.matches {
      if entries[match.personLabel] == nil { order.append(match.personLabel) }
      let number = photoNumbers[match.imageID].map(String.init) ?? "?"
      let distance = match.distance.map { String(format: " d=%.3f", $0) } ?? " (first)"
      entries[match.personLabel, default: []].append("photo \(number)\(distance)")
    }
    for label in order {
      log.debug("person \(label): \(entries[label, default: []].joined(separator: "; "))")
    }
  }

  /// Every swap the engine tried and every person it could not fix, so a surprising result can be explained.
  private func logSwapAttempts(of output: FinalTakeOutput, to log: Logger) {
    for attempt in output.details?.attempts ?? [] {
      log.debug("""
        \(attempt.kind) \(attempt.label) from photo \(attempt.sourcePhotoID): accepted=\(attempt.accepted) \
        align=\(attempt.alignmentError) edge=\(attempt.edgeMismatch) note=\(attempt.note)
        """)
    }
    for person in output.details?.unfixed ?? [] {
      log.debug("unfixed \(person.label): \(person.reason)")
    }
  }
}
