import CoreGraphics
import FinalTakeCore
import Foundation
import Testing
@testable import FinalTake_Lite

/// A saver that records what it was given, or fails on purpose, or waits to be released.
final class FakePhotoSaver: PhotoSaving, @unchecked Sendable {
  private let lock = NSLock()
  private var saved: [EncodedPhoto] = []
  private var waiting: CheckedContinuation<Void, Never>?
  var error: Error?
  /// When true, `save` waits until `release()`.
  var holdsSaves = false

  var savedPhotos: [EncodedPhoto] { lock.withLock { saved } }
  var isWaiting: Bool { lock.withLock { waiting != nil } }

  func save(_ photo: EncodedPhoto) async throws {
    if holdsSaves {
      await withCheckedContinuation { continuation in lock.withLock { waiting = continuation } }
    }
    if let error { throw error }
    lock.withLock { saved.append(photo) }
  }

  func release() {
    lock.withLock { waiting?.resume(); waiting = nil }
  }
}

/// Saving: what is saved, and what the user sees when it works or fails (spec, Final Take and Saved output).
@MainActor
struct SaveControllerTests {
  private let date = Date(timeIntervalSinceReferenceDate: 800_000_000)
  private let place = PhotoLocation(latitude: 40.7128, longitude: -74.006, altitude: nil)

  private func makeOutput() -> FinalTakeOutput {
    let context = CGContext(data: nil, width: 128, height: 128, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.displayP3)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return FinalTakeOutput(image: context.makeImage()!, baseImageID: "base", outcome: .improved,
                           improvedFaceCount: 1, unimprovedFaceCount: 0)
  }

  private func basePhoto(at seconds: Double? = nil) -> SelectedPhoto {
    PhotoFixtures.selectedPhoto("base", at: seconds)
  }

  @Test func theLibrarysDateAndLocationOfTheBasePhotoAreSaved() async throws {
    let library = FakePhotoLibrary()
    library.metadataByID["base"] = PhotoMetadata(captureDate: date, location: place)
    let saver = FakePhotoSaver()
    let controller = SaveController()

    let worked = await controller.save(makeOutput(), basePhoto: basePhoto(), library: library, saver: saver)

    #expect(worked)
    let saved = try #require(saver.savedPhotos.first)
    #expect(saved.metadata == PhotoMetadata(captureDate: date, location: place))
    let inFile = PhotoMetadataReader.read(from: saved.data)
    #expect(inFile.captureDate == date)
    #expect(inFile.location != nil)
    #expect(controller.alertMessage == nil)
  }

  @Test func withoutLibraryMetadataTheDateOnHomeIsUsedAndThereIsNoLocation() async throws {
    let saver = FakePhotoSaver()
    let controller = SaveController()

    _ = await controller.save(makeOutput(), basePhoto: basePhoto(at: 100), library: FakePhotoLibrary(), saver: saver)

    let saved = try #require(saver.savedPhotos.first)
    #expect(saved.metadata.captureDate == PhotoFixtures.start.addingTimeInterval(100))
    #expect(saved.metadata.location == nil)
  }

  @Test func refusedPermissionKeepsTheUserHereWithAnExplanation() async {
    let saver = FakePhotoSaver()
    saver.error = PhotoSaveError.permissionDenied
    let controller = SaveController()

    let worked = await controller.save(makeOutput(), basePhoto: basePhoto(), library: FakePhotoLibrary(), saver: saver)

    #expect(!worked)
    #expect(controller.alertMessage?.contains("Settings > Privacy & Security > Photos > FinalTake Lite") == true)
    #expect(!controller.isSaving)
  }

  @Test func aFailureShowsWhatWentWrong() async {
    let saver = FakePhotoSaver()
    saver.error = PhotoSaveError.failed
    let controller = SaveController()

    let worked = await controller.save(makeOutput(), basePhoto: basePhoto(), library: FakePhotoLibrary(), saver: saver)

    #expect(!worked)
    #expect(controller.alertMessage == "Your Final Take couldn't be saved. Please try again.")
  }

  @Test func anUnexpectedErrorGetsTheSameGenericMessage() async {
    struct Surprise: Error {}
    let saver = FakePhotoSaver()
    saver.error = Surprise()
    let controller = SaveController()

    _ = await controller.save(makeOutput(), basePhoto: basePhoto(), library: FakePhotoLibrary(), saver: saver)

    #expect(controller.alertMessage == PhotoSaveError.failed.message)
  }

  @Test func okDismissesTheAlert() async {
    let saver = FakePhotoSaver()
    saver.error = PhotoSaveError.failed
    let controller = SaveController()
    _ = await controller.save(makeOutput(), basePhoto: basePhoto(), library: FakePhotoLibrary(), saver: saver)
    controller.dismissAlert()
    #expect(controller.alertMessage == nil)
  }

  @Test func theButtonsStayDisabledWhileSavingAndASecondSaveIsIgnored() async {
    let saver = FakePhotoSaver()
    saver.holdsSaves = true
    let controller = SaveController()
    let output = makeOutput()
    let library = FakePhotoLibrary()
    let first = Task { await controller.save(output, basePhoto: basePhoto(), library: library, saver: saver) }
    while !saver.isWaiting { await Task.yield() }

    #expect(controller.isSaving)
    #expect(await controller.save(output, basePhoto: basePhoto(), library: library, saver: saver) == false)

    saver.release()
    #expect(await first.value)
    #expect(!controller.isSaving)
    #expect(saver.savedPhotos.count == 1)
  }

  @Test func everyFailureHasAMessage() {
    for error in [PhotoSaveError.permissionDenied, .encodingFailed, .failed] {
      #expect(!error.message.isEmpty)
    }
  }
}
