import CoreGraphics
import FinalTakeCore
import Foundation
import Testing
import UIKit
@testable import FinalTake_Lite

/// A library whose full-size loading waits until the test lets it go, so a run can be cancelled mid-way.
final class GatedPhotoLibrary: PhotoLibraryProviding, @unchecked Sendable {
  private let continuationLock = NSLock()
  private var waiting: CheckedContinuation<Void, Never>?
  private(set) var requestedIDs: [String] = []
  var currentAccess: PhotoAccess { .full }

  func requestAccess() async -> PhotoAccess { .full }
  func newestPhotos(limit: Int) async -> [LibraryPhoto] { [] }
  func thumbnail(for id: String) async -> UIImage? { nil }
  func identifiersStillInLibrary(from ids: [String]) async -> Set<String> { Set(ids) }
  func metadata(for id: String) async -> PhotoMetadata? { nil }

  func imageData(for id: String) async -> Data? {
    requestedIDs.append(id)
    await withCheckedContinuation { continuation in
      continuationLock.withLock { waiting = continuation }
    }
    return nil
  }

  /// True once a load is waiting to be released.
  var isWaiting: Bool { continuationLock.withLock { waiting != nil } }

  func release() {
    continuationLock.withLock { waiting?.resume(); waiting = nil }
  }
}

/// The generation flow up to the engine. The engine itself is never replaced (spec, Testing), so the
/// runs that reach it are covered by the UI tests on an iPhone.
/// Serialized: every run switches the screen's idle timer, which is shared by the whole app.
@MainActor
@Suite(.serialized)
struct GenerationControllerTests {
  private let twoPhotos = [PhotoFixtures.selectedPhoto("a", at: 0), PhotoFixtures.selectedPhoto("b", at: 20)]

  @Test func aPhotoThatCannotBeLoadedShowsTheLoadFailedAlert() async {
    let controller = GenerationController()
    controller.start(photos: twoPhotos, library: FakePhotoLibrary())
    #expect(controller.showsOverlay)
    await controller.waitUntilFinished()
    #expect(!controller.showsOverlay)
    #expect(controller.take == nil)
    #expect(controller.alertMessage?.hasPrefix("One of your photos couldn't be loaded") == true)
    #expect(!controller.isBusy)
  }

  @Test func photoDataThatIsNotAnImageShowsTheLoadFailedAlert() async {
    let library = FakePhotoLibrary()
    library.dataByID = ["a": Data([0, 1, 2]), "b": Data([3, 4, 5])]
    let controller = GenerationController()
    controller.start(photos: twoPhotos, library: library)
    await controller.waitUntilFinished()
    #expect(controller.alertMessage?.hasPrefix("One of your photos couldn't be loaded") == true)
  }

  @Test func okDismissesTheAlert() async {
    let controller = GenerationController()
    controller.start(photos: twoPhotos, library: FakePhotoLibrary())
    await controller.waitUntilFinished()
    controller.dismissAlert()
    #expect(controller.alertMessage == nil)
  }

  @Test func cancelHidesTheOverlayAtOnceAndShowsNoAlert() async {
    let library = GatedPhotoLibrary()
    let controller = GenerationController()
    controller.start(photos: twoPhotos, library: library)
    while !library.isWaiting { await Task.yield() }
    controller.cancel()
    #expect(!controller.showsOverlay)
    #expect(controller.isBusy)
    library.release()
    await controller.waitUntilFinished()
    #expect(controller.alertMessage == nil)
    #expect(controller.take == nil)
    #expect(!controller.isBusy)
    // The second photo is never requested: the run stopped before it.
    #expect(library.requestedIDs == ["a"])
  }

  @Test func anAlreadyBestResultMarksTheBestPhotoUntilTheSetChanges() async {
    let model = HomeViewModel(photos: twoPhotos, library: FakePhotoLibrary())
    model.generation.show(.success(alreadyBestOutput(base: "b")))
    #expect(model.generation.bestPhotoID == "b")
    #expect(model.generation.alertMessage?.contains("marked with a star") == true)
    model.remove(twoPhotos[0])
    #expect(model.generation.bestPhotoID == nil)
  }

  @Test func addingOrClearingPhotosRemovesTheMark() {
    let model = HomeViewModel(photos: twoPhotos, library: FakePhotoLibrary())
    model.generation.show(.success(alreadyBestOutput(base: "a")))
    model.addPickedPhotos([PhotoFixtures.selectedPhoto("c", at: 40)])
    #expect(model.generation.bestPhotoID == nil)
    model.generation.show(.success(alreadyBestOutput(base: "a")))
    model.reset()
    #expect(model.generation.bestPhotoID == nil)
  }

  @Test func otherAlertsMarkNoPhoto() {
    let controller = GenerationController()
    controller.show(.success(alreadyBestOutput(base: "a")))
    controller.show(.failure(.noFacesDetected))
    #expect(controller.bestPhotoID == nil)
  }

  /// A 1 x 1 pixel result: only the outcome and the base photo matter here.
  private func alreadyBestOutput(base: String) -> FinalTakeOutput {
    let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    return FinalTakeOutput(image: context!.makeImage()!, baseImageID: base, outcome: .alreadyBest,
                           improvedFaceCount: 0, unimprovedFaceCount: 0)
  }

  @Test func theScreenStaysAwakeOnlyWhileRunning() async {
    let controller = GenerationController()
    controller.start(photos: twoPhotos, library: FakePhotoLibrary())
    #expect(UIApplication.shared.isIdleTimerDisabled)
    await controller.waitUntilFinished()
    #expect(!UIApplication.shared.isIdleTimerDisabled)
  }

  @Test func aSecondStartIsIgnoredWhileRunning() async {
    let library = GatedPhotoLibrary()
    let controller = GenerationController()
    controller.start(photos: twoPhotos, library: library)
    while !library.isWaiting { await Task.yield() }
    controller.start(photos: twoPhotos, library: library)
    library.release()
    await controller.waitUntilFinished()
    #expect(library.requestedIDs == ["a"])
  }
}

/// How the progress bar is shared between loading and the engine (spec, Loading photos).
struct GenerationProgressTests {
  @Test func loadingFillsTheFirstTwentyPercent() {
    #expect(GenerationRunner.loadingProgress(loaded: 0, of: 4) == 0)
    #expect(abs(GenerationRunner.loadingProgress(loaded: 2, of: 4) - 0.1) < 0.0001)
    #expect(abs(GenerationRunner.loadingProgress(loaded: 4, of: 4) - 0.2) < 0.0001)
  }

  @Test func theEngineFillsTheRest() {
    #expect(abs(GenerationRunner.engineProgress(0) - 0.2) < 0.0001)
    #expect(abs(GenerationRunner.engineProgress(0.5) - 0.6) < 0.0001)
    #expect(abs(GenerationRunner.engineProgress(1) - 1) < 0.0001)
  }
}
