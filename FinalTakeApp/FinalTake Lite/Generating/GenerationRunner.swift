import FinalTakeCore
import Foundation

/// Loads the selected photos one at a time and runs the engine on them, off the main thread.
nonisolated enum GenerationRunner {
  /// Loading the photos fills the first part of the progress bar, the engine the rest (spec, Loading photos).
  static let loadingShare = 0.2

  /// Progress after `loaded` of `total` photos have been loaded.
  static func loadingProgress(loaded: Int, of total: Int) -> Double {
    guard total > 0 else { return 0 }
    return loadingShare * Double(loaded) / Double(total)
  }

  /// Maps the engine's own 0...1 onto the part of the bar after loading.
  static func engineProgress(_ fraction: Double) -> Double {
    loadingShare + (1 - loadingShare) * fraction
  }

  /// Loads the photos, runs the engine and returns the outcome. Never throws: every failure, including
  /// cancellation, is a `FinalTakeError` so `GenerationOutcome` can decide what to show.
  /// - Parameter progress: called with increasing values from 0 to 1, from any thread.
  @concurrent
  static func run(
    photos: [SelectedPhoto],
    library: any PhotoLibraryProviding,
    progress: @escaping @Sendable (Double) -> Void
  ) async -> Result<FinalTakeOutput, FinalTakeError> {
    do {
      let inputs = try await loadInputs(photos, library: library, progress: progress)
      let output = try await FinalTakeEngine().generate(from: inputs) { progress(engineProgress($0)) }
      return .success(output)
    } catch let error as FinalTakeError {
      return .failure(error)
    } catch is CancellationError {
      return .failure(.cancelled)
    } catch {
      return .failure(.internalFailure(String(describing: error)))
    }
  }

  /// One photo at a time: its file data is released as soon as it has been decoded.
  private static func loadInputs(
    _ photos: [SelectedPhoto],
    library: any PhotoLibraryProviding,
    progress: @Sendable (Double) -> Void
  ) async throws -> [FinalTakeInput] {
    var inputs: [FinalTakeInput] = []
    progress(0)
    for photo in photos {
      try Task.checkCancellation()
      guard let data = await FullPhotoLoader.data(for: photo, library: library) else {
        throw FinalTakeError.imageLoadFailed(id: photo.id)
      }
      inputs.append(try FinalTakeInput(id: photo.id, imageData: data, captureDate: photo.captureDate))
      progress(loadingProgress(loaded: inputs.count, of: photos.count))
    }
    return inputs
  }
}
