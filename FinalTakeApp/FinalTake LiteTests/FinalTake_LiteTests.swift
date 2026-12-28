import Testing
import UIKit
@testable import FinalTake_Lite

/// The grid rules from the spec: 1–2 photos → 1 column, 3–6 → 2, 7–10 → 3.
@MainActor
struct HomeGridLayoutTests {
  @Test(arguments: [(0, 1), (1, 1), (2, 1), (3, 2), (6, 2), (7, 3), (10, 3)])
  func columnCountFollowsThePhotoCount(photoCount: Int, expectedColumns: Int) {
    #expect(HomeGridLayout.columnCount(forPhotoCount: photoCount) == expectedColumns)
  }

  @Test func lastRowMayBeShorter() {
    let rows = HomeGridLayout.rows(of: Array(1...7), columnCount: 3)
    #expect(rows == [[1, 2, 3], [4, 5, 6], [7]])
  }

  @Test func noPhotosMakeNoRows() {
    #expect(HomeGridLayout.rows(of: [Int](), columnCount: 2).isEmpty)
  }
}

/// The partial-result line under the Final Take image (spec, Final Take).
@MainActor
struct PartialResultMessageTests {
  @Test func completeResultHasNoMessage() {
    #expect(PartialResultMessage.text(improvedFaceCount: 3, unimprovedFaceCount: 0, missingPersonCount: 0) == nil)
  }

  @Test func unimprovedFacesReportImprovedOfTotal() {
    let text = PartialResultMessage.text(improvedFaceCount: 2, unimprovedFaceCount: 1, missingPersonCount: 0)
    #expect(text == "Improved 2 of 3 faces. The others didn't have a better match.")
  }

  @Test func missingPersonHasItsOwnMessage() {
    let text = PartialResultMessage.text(improvedFaceCount: 3, unimprovedFaceCount: 0, missingPersonCount: 1)
    #expect(text == "Someone in your group isn't in this picture.")
  }

  @Test func unimprovedFacesWinWhenBothApply() {
    let text = PartialResultMessage.text(improvedFaceCount: 1, unimprovedFaceCount: 1, missingPersonCount: 1)
    #expect(text == "Improved 1 of 2 faces. The others didn't have a better match.")
  }
}

/// The Home buttons follow the photo count (spec, Home).
@MainActor
struct HomeViewModelTests {
  private func photos(_ count: Int) -> [SelectedPhoto] {
    (0..<count).map { SelectedPhoto(id: "photo-\($0)", thumbnail: UIImage()) }
  }

  @Test func generateNeedsTwoPhotos() {
    #expect(!HomeViewModel(photos: photos(0)).canGenerate)
    #expect(!HomeViewModel(photos: photos(1)).canGenerate)
    #expect(HomeViewModel(photos: photos(2)).canGenerate)
  }

  @Test func resetNeedsAtLeastOnePhoto() {
    #expect(!HomeViewModel(photos: photos(0)).canReset)
    #expect(HomeViewModel(photos: photos(1)).canReset)
  }

  @Test func choosingPhotosClosesAtTheEngineLimit() {
    #expect(HomeViewModel(photos: photos(9)).canAddPhotos)
    #expect(!HomeViewModel(photos: photos(10)).canAddPhotos)
  }

  @Test func removeAndResetChangeTheSet() {
    let viewModel = HomeViewModel(photos: photos(3))
    viewModel.remove(viewModel.photos[0])
    #expect(viewModel.photos.map(\.id) == ["photo-1", "photo-2"])
    viewModel.reset()
    #expect(viewModel.photos.isEmpty)
  }
}
