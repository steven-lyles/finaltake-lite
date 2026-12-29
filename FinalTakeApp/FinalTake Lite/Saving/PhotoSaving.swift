import CoreLocation
import Foundation
import Photos

/// Why saving to Photos did not work. Each case has a message that tells the user what to do.
nonisolated enum PhotoSaveError: Error, Equatable {
  /// The user has not allowed the app to add photos.
  case permissionDenied
  /// The image could not be turned into a file.
  case encodingFailed
  /// Photos refused the new photo.
  case failed

  var message: String {
    switch self {
    case .permissionDenied:
      String(localized: "FinalTake Lite can't save to Photos without permission. Allow access in Settings > Privacy & Security > Photos > FinalTake Lite, then try again.")
    case .encodingFailed:
      String(localized: "Your Final Take couldn't be prepared for saving. Please try again.")
    case .failed:
      String(localized: "Your Final Take couldn't be saved. Please try again.")
    }
  }
}

/// Where a Final Take is saved. Tests replace it with a fake.
nonisolated protocol PhotoSaving: Sendable {
  /// Adds `photo` to the library as a new photo. Throws `PhotoSaveError`.
  func save(_ photo: EncodedPhoto) async throws
}

/// Saves to the photo library with PhotoKit. It only ever adds a new photo and never edits an original.
nonisolated struct SystemPhotoSaver: PhotoSaving {
  func save(_ photo: EncodedPhoto) async throws {
    guard await hasPermission() else { throw PhotoSaveError.permissionDenied }
    do {
      try await PHPhotoLibrary.shared().performChanges {
        let options = PHAssetResourceCreationOptions()
        options.uniformTypeIdentifier = photo.typeIdentifier
        let request = PHAssetCreationRequest.forAsset()
        request.addResource(with: .photo, data: photo.data, options: options)
        if let date = photo.metadata.captureDate { request.creationDate = date }
        if let place = photo.metadata.location {
          request.location = CLLocation(
            coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude),
            altitude: place.altitude ?? 0,
            horizontalAccuracy: 0,
            verticalAccuracy: place.altitude == nil ? -1 : 0,
            timestamp: photo.metadata.captureDate ?? Date()
          )
        }
      }
    } catch {
      throw PhotoSaveError.failed
    }
  }

  /// Full or limited library access is enough. Otherwise the app asks for add-only access, once.
  private func hasPermission() async -> Bool {
    let library = PHPhotoLibrary.authorizationStatus(for: .readWrite)
    if library == .authorized || library == .limited { return true }
    var addOnly = PHPhotoLibrary.authorizationStatus(for: .addOnly)
    if addOnly == .notDetermined {
      addOnly = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
    }
    return addOnly == .authorized || addOnly == .limited
  }
}
