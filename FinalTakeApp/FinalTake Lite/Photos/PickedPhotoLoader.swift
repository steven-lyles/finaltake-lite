import ImageIO
import PhotosUI
import SwiftUI
import UIKit

/// Turns the photos chosen in the system picker into `SelectedPhoto`s.
///
/// Picked photos may not be readable through the photo library (limited or denied
/// access), so they are loaded from the picker item itself, never by identifier.
nonisolated enum PickedPhotoLoader {
  /// Loads each item in order. Items that fail to load are skipped.
  static func load(_ items: [PhotosPickerItem]) async -> [SelectedPhoto] {
    var photos: [SelectedPhoto] = []
    for item in items {
      guard let data = try? await item.loadTransferable(type: Data.self),
            let decoded = decode(data) else { continue }
      photos.append(SelectedPhoto(
        id: item.itemIdentifier ?? UUID().uuidString,
        thumbnail: decoded.thumbnail,
        captureDate: decoded.captureDate,
        source: .picked(item)
      ))
    }
    return photos
  }

  /// A thumbnail and the capture date from the image's metadata.
  static func decode(_ data: Data) -> (thumbnail: UIImage, captureDate: Date?)? {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: SystemPhotoLibrary.thumbnailPixelSize,
    ]
    guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    return (UIImage(cgImage: cgImage), PhotoMetadataReader.captureDate(in: properties))
  }
}
