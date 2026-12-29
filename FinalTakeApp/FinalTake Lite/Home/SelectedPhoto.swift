import PhotosUI
import SwiftUI
import UIKit

/// Where the full-size data of a selected photo comes from when it is generated.
nonisolated enum PhotoSource {
  /// The photo library, found by the photo's identifier.
  case library
  /// The picker item the photo came from. With limited or denied access the library may not be able
  /// to find a picked photo, so it is loaded from the item again.
  case picked(PhotosPickerItem)
}

/// One photo in the set shown on Home.
nonisolated struct SelectedPhoto: Identifiable {
  /// Stable identifier: a photo library identifier, or the picker item's identifier.
  let id: String
  /// A small version for the grid. The engine's full-size data is loaded later, at generation time.
  let thumbnail: UIImage
  /// When the photo was taken. Photos without a date are shown last.
  var captureDate: Date?
  /// How to load the full-size photo for the engine.
  var source: PhotoSource = .library
}
