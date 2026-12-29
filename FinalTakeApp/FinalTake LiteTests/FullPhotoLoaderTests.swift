import Foundation
import Testing
@testable import FinalTake_Lite

/// Loading the full-size data of a selected photo for the engine.
/// The picker path needs a real `PhotosPickerItem`, which tests can't create; it is checked on an iPhone.
struct FullPhotoLoaderTests {
  @Test func libraryPhotosAreLoadedByIdentifier() async {
    let library = FakePhotoLibrary()
    library.dataByID["shot-1"] = Data([1, 2, 3])
    let photo = PhotoFixtures.selectedPhoto("shot-1", at: 0)
    #expect(await FullPhotoLoader.data(for: photo, library: library) == Data([1, 2, 3]))
  }

  @Test func aLibraryPhotoThatCannotBeLoadedGivesNil() async {
    let photo = PhotoFixtures.selectedPhoto("deleted", at: 0)
    #expect(await FullPhotoLoader.data(for: photo, library: FakePhotoLibrary()) == nil)
  }
}
