#if DEBUG
import UIKit

/// A photo library with a fixed answer, for previews and UI tests. It exists in debug builds only.
nonisolated struct ScriptedPhotoLibrary: PhotoLibraryProviding {
  let access: PhotoAccess
  /// The photos the library holds, in any order.
  let photos: [SelectedPhoto]

  var currentAccess: PhotoAccess { access }

  func requestAccess() async -> PhotoAccess { access }

  func newestPhotos(limit: Int) async -> [LibraryPhoto] {
    guard access == .full || access == .limited else { return [] }
    let newestFirst = photos.sorted { ($0.captureDate ?? .distantPast) > ($1.captureDate ?? .distantPast) }
    return newestFirst.prefix(limit).map { LibraryPhoto(id: $0.id, captureDate: $0.captureDate) }
  }

  func thumbnail(for id: String) async -> UIImage? {
    photos.first { $0.id == id }?.thumbnail
  }

  func imageData(for id: String) async -> Data? {
    photos.first { $0.id == id }?.thumbnail.jpegData(compressionQuality: 0.95)
  }

  func metadata(for id: String) async -> PhotoMetadata? {
    photos.first { $0.id == id }.map { PhotoMetadata(captureDate: $0.captureDate) }
  }

  func identifiersStillInLibrary(from ids: [String]) async -> Set<String> {
    Set(ids).intersection(photos.map(\.id))
  }
}

/// How a debug build chooses its photo library, from launch arguments.
///
/// - `-seedSamplePhotos`: the library holds the six sample photos.
/// - `-fakePhotoAccess full|limited|denied`: the access level to report. Defaults to `full`.
/// - Neither argument: the real photo library.
enum LaunchPhotoLibrary {
  static var library: any PhotoLibraryProviding {
    let arguments = ProcessInfo.processInfo.arguments
    let seeded = arguments.contains("-seedSamplePhotos")
    guard seeded || arguments.contains("-fakePhotoAccess") else { return SystemPhotoLibrary() }
    return ScriptedPhotoLibrary(access: requestedAccess(in: arguments), photos: seeded ? SampleData.photos : [])
  }

  private static func requestedAccess(in arguments: [String]) -> PhotoAccess {
    guard let index = arguments.firstIndex(of: "-fakePhotoAccess"), index + 1 < arguments.count else { return .full }
    switch arguments[index + 1] {
    case "limited": return .limited
    case "denied": return .denied
    default: return .full
    }
  }
}

extension HomeViewModel {
  /// A view model for previews: no prompts, no real library.
  static func preview(photos: [SelectedPhoto], access: PhotoAccess = .full) -> HomeViewModel {
    HomeViewModel(photos: photos, library: ScriptedPhotoLibrary(access: access, photos: photos))
  }
}
#endif
