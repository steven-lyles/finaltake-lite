import Foundation
import PhotosUI
import SwiftUI

/// Loads the full-size file data of a selected photo for the engine, one photo at a time.
nonisolated enum FullPhotoLoader {
  /// The photo's file data, or nil if it can't be loaded (deleted, offline, or the picker item expired).
  static func data(for photo: SelectedPhoto, library: any PhotoLibraryProviding) async -> Data? {
    switch photo.source {
    case .library:
      return await library.imageData(for: photo.id)
    case .picked(let item):
      return try? await item.loadTransferable(type: Data.self)
    }
  }
}
