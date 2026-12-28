import Foundation
import Testing
@testable import FinalTakeCore

/// The parts of the engine that run before Vision is needed.
struct FinalTakeEngineTests {
  private func inputs(_ count: Int) -> [FinalTakeInput] {
    (0..<count).map { FinalTakeInput(id: "\($0)", image: TestFixtures.image()) }
  }

  @Test func onePhotoIsNotEnough() async {
    await #expect(throws: FinalTakeError.notEnoughImages(minimum: 2)) {
      _ = try await FinalTakeEngine().generate(from: inputs(1)) { _ in }
    }
  }

  @Test func elevenPhotosAreTooMany() async {
    await #expect(throws: FinalTakeError.tooManyImages(maximum: 10)) {
      _ = try await FinalTakeEngine().generate(from: inputs(11)) { _ in }
    }
  }

  @Test func cancellationIsReportedAsCancelled() async {
    let photos = inputs(2)
    let task = Task {
      withUnsafeCurrentTask { $0?.cancel() }
      return try await FinalTakeEngine().generate(from: photos) { _ in }
    }
    await #expect(throws: FinalTakeError.cancelled) { _ = try await task.value }
  }

  @Test func unreadableDataNamesThePhoto() {
    #expect(throws: FinalTakeError.imageLoadFailed(id: "broken")) {
      _ = try FinalTakeInput(id: "broken", imageData: Data([1, 2, 3]))
    }
  }

  @Test func nothingToFixIsAlreadyBest() {
    let decision = BaseDecision(basePhotoID: 0, candidates: [], needsFix: [], missing: [], unfixable: [], reason: "")
    let result = FinalTakeResult(basePhotoID: 0, image: TestFixtures.image(), attempts: [], unfixed: [],
                                 judged: true, note: "")
    #expect(FinalTakeEngine.output(from: result, decision: decision, baseImageID: "a").outcome == .alreadyBest)
  }

  @Test func someoneMissingIsCountedSeparately() {
    let decision = BaseDecision(basePhotoID: 0, candidates: [], needsFix: [], missing: [4], unfixable: [], reason: "")
    let result = FinalTakeResult(basePhotoID: 0, image: TestFixtures.image(), attempts: [],
                                 unfixed: [Unfixed(personID: 4, label: "P5", reason: "not in the base photo")],
                                 judged: true, note: "")
    let output = FinalTakeEngine.output(from: result, decision: decision, baseImageID: "a")
    #expect(output.outcome == .couldNotImprove)
    #expect(output.missingPersonCount == 1)
    #expect(output.unimprovedFaceCount == 0)
  }
}
