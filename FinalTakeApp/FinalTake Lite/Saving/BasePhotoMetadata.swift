import Foundation
import PhotosUI
import SwiftUI

/// Finds the date and location of the photo a Final Take is built on (spec, Saved output).
nonisolated enum BasePhotoMetadata {
  /// A library photo asks the library. A picked photo reads its own file, because the library may not be able
  /// to see it, and the picker may have removed its location. Without a stored date, the date Home already has
  /// is used.
  static func load(for photo: SelectedPhoto, library: any PhotoLibraryProviding) async -> PhotoMetadata {
    var metadata: PhotoMetadata?
    switch photo.source {
    case .library:
      metadata = await library.metadata(for: photo.id)
    case .picked(let item):
      if let data = try? await item.loadTransferable(type: Data.self) {
        metadata = PhotoMetadataReader.read(from: data)
      }
    }
    var result = metadata ?? PhotoMetadata()
    if result.captureDate == nil { result.captureDate = photo.captureDate }
    return result
  }
}
