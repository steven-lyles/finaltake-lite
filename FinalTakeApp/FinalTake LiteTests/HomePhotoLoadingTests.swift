import Foundation
import Testing
import UIKit
@testable import FinalTake_Lite

/// A photo library that tests can change between calls.
final class FakePhotoLibrary: PhotoLibraryProviding, @unchecked Sendable {
  var access: PhotoAccess
  /// What the user answers when asked for access.
  var accessAfterAsking: PhotoAccess
  /// Photos in the library, in any order.
  var photos: [LibraryPhoto]
  private(set) var askedForAccess = false
  private(set) var fetchCount = 0

  init(access: PhotoAccess = .full, photos: [LibraryPhoto] = []) {
    self.access = access
    self.accessAfterAsking = access
    self.photos = photos
  }

  var currentAccess: PhotoAccess { access }

  func requestAccess() async -> PhotoAccess {
    if access == .notDetermined {
      askedForAccess = true
      access = accessAfterAsking
    }
    return access
  }

  func newestPhotos(limit: Int) async -> [LibraryPhoto] {
    fetchCount += 1
    let newestFirst = photos.sorted { ($0.captureDate ?? .distantPast) > ($1.captureDate ?? .distantPast) }
    return Array(newestFirst.prefix(limit))
  }

  func thumbnail(for id: String) async -> UIImage? { UIImage() }

  /// File data by photo identifier, for tests that load full-size photos.
  var dataByID: [String: Data] = [:]

  func imageData(for id: String) async -> Data? { dataByID[id] }

  /// Metadata by photo identifier, for tests that save.
  var metadataByID: [String: PhotoMetadata] = [:]

  func metadata(for id: String) async -> PhotoMetadata? { metadataByID[id] }

  func identifiersStillInLibrary(from ids: [String]) async -> Set<String> {
    Set(ids).intersection(photos.map(\.id))
  }

  /// Six photos 20 seconds apart: `shot-0` is the oldest.
  static func sixShots() -> [LibraryPhoto] {
    (0..<6).map { PhotoFixtures.libraryPhoto("shot-\($0)", at: Double($0) * 20) }
  }
}

/// How the access states and auto-load shape Home (spec, Launch and photo access).
@MainActor
struct HomeAccessTests {
  @Test func fullAccessLoadsTheLatestShotsOldestFirst() async {
    let viewModel = HomeViewModel(library: FakePhotoLibrary(photos: FakePhotoLibrary.sixShots()))
    await viewModel.start()
    #expect(viewModel.photos.map(\.id) == (0..<6).map { "shot-\($0)" })
    #expect(!viewModel.showsLimitedNotice)
    #expect(!viewModel.showsDeniedNotice)
  }

  @Test func limitedAccessLoadsTheSamePhotosAndShowsTheNotice() async {
    let viewModel = HomeViewModel(library: FakePhotoLibrary(access: .limited, photos: FakePhotoLibrary.sixShots()))
    await viewModel.start()
    #expect(viewModel.photos.count == 6)
    #expect(viewModel.showsLimitedNotice)
  }

  @Test func theLimitedNoticeCanBeDismissed() async {
    let viewModel = HomeViewModel(library: FakePhotoLibrary(access: .limited, photos: FakePhotoLibrary.sixShots()))
    await viewModel.start()
    viewModel.dismissLimitedNotice()
    #expect(!viewModel.showsLimitedNotice)
  }

  @Test func deniedAccessShowsTheNoPhotosScreenWithTheSettingsMessage() async {
    let library = FakePhotoLibrary(access: .denied, photos: FakePhotoLibrary.sixShots())
    let viewModel = HomeViewModel(library: library)
    await viewModel.start()
    #expect(viewModel.photos.isEmpty)
    #expect(viewModel.showsDeniedNotice)
    #expect(viewModel.needsMorePhotos)
    #expect(viewModel.canAddPhotos)
    #expect(library.fetchCount == 0)
  }

  @Test func theFirstLaunchAsksForAccessAndThenLoads() async {
    let library = FakePhotoLibrary(access: .notDetermined, photos: FakePhotoLibrary.sixShots())
    library.accessAfterAsking = .full
    let viewModel = HomeViewModel(library: library)
    await viewModel.start()
    #expect(library.askedForAccess)
    #expect(viewModel.access == .full)
    #expect(viewModel.photos.count == 6)
  }

  @Test func refusingTheFirstQuestionLeavesTheNoPhotosScreen() async {
    let library = FakePhotoLibrary(access: .notDetermined, photos: FakePhotoLibrary.sixShots())
    library.accessAfterAsking = .denied
    let viewModel = HomeViewModel(library: library)
    await viewModel.start()
    #expect(viewModel.photos.isEmpty)
    #expect(viewModel.showsDeniedNotice)
  }

  @Test func fewerThanTwoQualifyingPhotosShowTheNoPhotosScreen() async {
    let library = FakePhotoLibrary(photos: [PhotoFixtures.libraryPhoto("lonely", at: 0)])
    let viewModel = HomeViewModel(library: library)
    await viewModel.start()
    #expect(viewModel.photos.isEmpty)
    #expect(!viewModel.showsDeniedNotice)
  }
}
