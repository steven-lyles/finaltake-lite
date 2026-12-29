import UIKit

/// How much of the photo library the user has let the app see.
nonisolated enum PhotoAccess: Equatable, Sendable {
  /// The permission question has not been answered yet.
  case notDetermined
  case full
  /// The user chose a subset of photos to share.
  case limited
  /// Denied or restricted. The photo picker still works.
  case denied
}

/// A photo in the library, before its thumbnail is loaded.
nonisolated struct LibraryPhoto: Equatable, Sendable {
  /// The photo library's local identifier.
  let id: String
  let captureDate: Date?
}

/// The photo library as the app sees it. Tests replace it with a fake (spec, Testing).
nonisolated protocol PhotoLibraryProviding: Sendable {
  /// The current access level, without asking the user.
  var currentAccess: PhotoAccess { get }

  /// Asks for access if the question is still open, then returns the resulting level.
  func requestAccess() async -> PhotoAccess

  /// The newest `limit` photos, newest first. Videos and screenshots are left out.
  func newestPhotos(limit: Int) async -> [LibraryPhoto]

  /// A small version of the photo for the grid, or nil if it can't be loaded.
  func thumbnail(for id: String) async -> UIImage?

  /// The file data of the photo's current version (edits included), for the engine. May download the photo
  /// from iCloud. Nil if it can't be loaded.
  func imageData(for id: String) async -> Data?

  /// The date and location the library has for a photo, or nil if it can't be found (it was deleted, or the
  /// app can't see it with limited access).
  func metadata(for id: String) async -> PhotoMetadata?

  /// The identifiers from `ids` that still exist in the library.
  func identifiersStillInLibrary(from ids: [String]) async -> Set<String>
}
