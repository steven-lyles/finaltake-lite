import FinalTakeCore
import Observation

/// The photos on Home and the rules for what the buttons may do.
@Observable
final class HomeViewModel {
  private(set) var photos: [SelectedPhoto]

  init(photos: [SelectedPhoto] = []) {
    self.photos = photos
  }

  /// Generate needs at least the engine's minimum number of photos.
  var canGenerate: Bool { photos.count >= FinalTakeEngine.minimumImageCount }

  /// Reset is available as soon as there is one photo to clear.
  var canReset: Bool { !photos.isEmpty }

  /// The photo picker is closed once the set is full.
  var canAddPhotos: Bool { photos.count < FinalTakeEngine.maximumImageCount }

  /// Shows "Add at least 2 photos" until Generate becomes possible.
  var needsMorePhotos: Bool { !canGenerate }

  /// Removes a photo from the set. The photo stays in the library.
  func remove(_ photo: SelectedPhoto) {
    photos.removeAll { $0.id == photo.id }
  }

  /// Clears the set at once, without a prompt.
  func reset() {
    photos.removeAll()
  }

  func generate() {
    // TODO: Implement (Milestone 3: load photos, run the engine, show progress and the result)
  }

  func choosePhotos() {
    // TODO: Implement (Milestone 2: open the photo picker)
  }
}
