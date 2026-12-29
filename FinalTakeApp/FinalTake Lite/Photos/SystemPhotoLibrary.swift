import Photos
import UIKit

/// The real photo library, through PhotoKit.
nonisolated struct SystemPhotoLibrary: PhotoLibraryProviding {
  /// Longest side, in pixels, of the thumbnails shown on Home.
  static let thumbnailPixelSize: CGFloat = 900

  var currentAccess: PhotoAccess {
    Self.access(from: PHPhotoLibrary.authorizationStatus(for: .readWrite))
  }

  func requestAccess() async -> PhotoAccess {
    Self.access(from: await PHPhotoLibrary.requestAuthorization(for: .readWrite))
  }

  func newestPhotos(limit: Int) async -> [LibraryPhoto] {
    let options = PHFetchOptions()
    options.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
    // Images only, and no screenshots.
    options.predicate = NSPredicate(
      format: "mediaType == %d AND (mediaSubtypes & %d) == 0",
      PHAssetMediaType.image.rawValue,
      PHAssetMediaSubtype.photoScreenshot.rawValue
    )
    options.fetchLimit = limit
    let result = PHAsset.fetchAssets(with: options)
    return result.objects(at: IndexSet(0..<result.count)).map {
      LibraryPhoto(id: $0.localIdentifier, captureDate: $0.creationDate)
    }
  }

  func thumbnail(for id: String) async -> UIImage? {
    guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { return nil }
    let options = PHImageRequestOptions()
    options.deliveryMode = .highQualityFormat
    // iOS may download the photo from iCloud. This is the app's only network use.
    options.isNetworkAccessAllowed = true
    let side = Self.thumbnailPixelSize
    return await withCheckedContinuation { continuation in
      PHImageManager.default().requestImage(
        for: asset, targetSize: CGSize(width: side, height: side), contentMode: .aspectFill, options: options
      ) { image, _ in
        continuation.resume(returning: image)
      }
    }
  }

  func imageData(for id: String) async -> Data? {
    guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { return nil }
    let options = PHImageRequestOptions()
    options.version = .current
    options.deliveryMode = .highQualityFormat
    // Photos stored in iCloud are downloaded first.
    options.isNetworkAccessAllowed = true
    return await withCheckedContinuation { continuation in
      PHImageManager.default().requestImageDataAndOrientation(for: asset, options: options) { data, _, _, _ in
        continuation.resume(returning: data)
      }
    }
  }

  func metadata(for id: String) async -> PhotoMetadata? {
    guard let asset = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil).firstObject else { return nil }
    let location = asset.location.map {
      PhotoLocation(
        latitude: $0.coordinate.latitude,
        longitude: $0.coordinate.longitude,
        altitude: $0.verticalAccuracy >= 0 ? $0.altitude : nil
      )
    }
    return PhotoMetadata(captureDate: asset.creationDate, location: location)
  }

  func identifiersStillInLibrary(from ids: [String]) async -> Set<String> {
    let result = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
    return Set(result.objects(at: IndexSet(0..<result.count)).map(\.localIdentifier))
  }

  private static func access(from status: PHAuthorizationStatus) -> PhotoAccess {
    switch status {
    case .authorized: .full
    case .limited: .limited
    case .denied, .restricted: .denied
    case .notDetermined: .notDetermined
    @unknown default: .denied
    }
  }
}
