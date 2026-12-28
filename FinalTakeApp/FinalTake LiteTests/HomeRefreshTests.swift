import Foundation
import Testing
import UIKit
@testable import FinalTake_Lite

/// Coming back from the background, and adding photos from the picker (spec, Home and Photo picker).
@MainActor
struct HomeRefreshTests {
  /// A view model that has finished its first auto-load of six photos.
  private func loadedViewModel(access: PhotoAccess = .full) async -> (HomeViewModel, FakePhotoLibrary) {
    let library = FakePhotoLibrary(access: access, photos: FakePhotoLibrary.sixShots())
    let viewModel = HomeViewModel(library: library)
    await viewModel.start()
    return (viewModel, library)
  }

  private func takeNewShots(in library: FakePhotoLibrary) {
    // Two new photos, an hour after the first six, which stay in the library.
    library.photos += [
      PhotoFixtures.libraryPhoto("new-0", at: 3600),
      PhotoFixtures.libraryPhoto("new-1", at: 3620),
    ]
  }

  // MARK: Refresh after the background

  @Test func returningLoadsNewShotsWhenTheSetIsUntouched() async {
    let (viewModel, library) = await loadedViewModel()
    takeNewShots(in: library)
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.map(\.id) == ["new-0", "new-1"])
  }

  @Test func removingAPhotoStopsAutoLoad() async {
    let (viewModel, library) = await loadedViewModel()
    viewModel.remove(viewModel.photos[0])
    takeNewShots(in: library)
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.count == 5)
  }

  @Test func clearingStopsAutoLoad() async {
    let (viewModel, library) = await loadedViewModel()
    viewModel.reset()
    takeNewShots(in: library)
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.isEmpty)
  }

  @Test func addingStopsAutoLoad() async {
    let (viewModel, library) = await loadedViewModel()
    // A photo picked from the library exists there too.
    library.photos.append(PhotoFixtures.libraryPhoto("picked", at: 5000))
    viewModel.addPickedPhotos([PhotoFixtures.selectedPhoto("picked", at: 5000)])
    takeNewShots(in: library)
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.count == 7)
  }

  @Test func generatingStopsAutoLoad() async {
    let (viewModel, library) = await loadedViewModel()
    viewModel.generate()
    takeNewShots(in: library)
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.count == 6)
  }

  @Test func accessGrantedInSettingsLoadsThePhotosOnReturn() async {
    let library = FakePhotoLibrary(access: .denied, photos: FakePhotoLibrary.sixShots())
    let viewModel = HomeViewModel(library: library)
    await viewModel.start()
    library.access = .full
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.count == 6)
    #expect(!viewModel.showsDeniedNotice)
  }

  // MARK: Deleted photos

  @Test func aChosenPhotoDeletedFromTheLibraryIsDropped() async {
    let (viewModel, library) = await loadedViewModel()
    viewModel.remove(viewModel.photos[5])
    library.photos.removeAll { $0.id == "shot-2" }
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.map(\.id) == ["shot-0", "shot-1", "shot-3", "shot-4"])
  }

  @Test func withLimitedAccessAMissingPhotoIsKeptBecauseItMayJustBeHidden() async {
    let (viewModel, library) = await loadedViewModel(access: .limited)
    viewModel.addPickedPhotos([PhotoFixtures.selectedPhoto("picked", at: 5000)])
    library.photos.removeAll { $0.id == "picked" }
    await viewModel.refreshFromLibrary()
    #expect(viewModel.photos.contains { $0.id == "picked" })
  }

  // MARK: Picker

  @Test func pickedPhotosAreAddedToThoseOnHome() async {
    let (viewModel, _) = await loadedViewModel()
    viewModel.addPickedPhotos([PhotoFixtures.selectedPhoto("picked", at: 5000)])
    #expect(viewModel.photos.count == 7)
    #expect(viewModel.photos.last?.id == "picked")
    #expect(viewModel.freePlaces == 3)
  }

  @Test func aPhotoAlreadyOnHomeIsNotAddedTwice() async {
    let (viewModel, _) = await loadedViewModel()
    viewModel.addPickedPhotos([PhotoFixtures.selectedPhoto("shot-3", at: 60)])
    #expect(viewModel.photos.count == 6)
  }

  @Test func theSetClosesAtTheLimit() async {
    let (viewModel, _) = await loadedViewModel()
    let extra = (0..<6).map { PhotoFixtures.selectedPhoto("extra-\($0)", at: Double(5000 + $0)) }
    viewModel.addPickedPhotos(extra)
    #expect(viewModel.photos.count == 10)
    #expect(viewModel.freePlaces == 0)
    #expect(!viewModel.canAddPhotos)
  }

  @Test func pickingWorksWithoutPhotoAccess() async {
    let viewModel = HomeViewModel(library: FakePhotoLibrary(access: .denied))
    await viewModel.start()
    viewModel.addPickedPhotos([
      PhotoFixtures.selectedPhoto("a", at: 1),
      PhotoFixtures.selectedPhoto("b", at: 2),
    ])
    #expect(viewModel.canGenerate)
    #expect(!viewModel.showsDeniedNotice)
  }
}
