import UIKit

/// One photo in the set shown on Home.
nonisolated struct SelectedPhoto: Identifiable {
  /// Stable identifier: a photo library identifier, or the picker item's identifier.
  let id: String
  /// A small version for the grid. The engine's full-size data is loaded later, at generation time.
  let thumbnail: UIImage
  /// When the photo was taken. Photos without a date are shown last.
  var captureDate: Date?
}
