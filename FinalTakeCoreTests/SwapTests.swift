import CoreGraphics
import Testing
@testable import FinalTakeCore

struct SwapTests {
  /// Regression: a face without landmarks used to stop the whole run.
  @Test func unalignableFaceIsReportedNotThrown() throws {
    let photos = [TestFixtures.photo(0), TestFixtures.photo(1)]
    let faces = [TestFixtures.face(0, photo: 0, x: 100), TestFixtures.face(1, photo: 1, x: 100)]
    let scores = TestFixtures.scores([TestFixtures.score(0, acceptable: false), TestFixtures.score(1)])
    let people = TestFixtures.people([[0: 0, 1: 1]])
    let decision = BaseDecision(basePhotoID: 0, candidates: [], needsFix: [0], missing: [], unfixable: [], reason: "")

    let result = try FinalTakeBuilder.build(photos: photos, faces: faces, scores: scores, people: people,
                                            decision: decision, thresholds: Thresholds(), judge: true)
    #expect(result.accepted.isEmpty)
    #expect(result.unfixed.map(\.personID) == [0])
    let output = FinalTakeEngine.output(from: result, decision: decision, baseImageID: "a")
    #expect(output.outcome == .couldNotImprove)
    #expect(output.unimprovedFaceCount == 1)
  }

  @Test(arguments: [true, false])
  func swapKeepsTheBasePhotosColorProfile(sourceIsDisplayP3: Bool) throws {
    let sourceSpace = sourceIsDisplayP3 ? CGColorSpace.displayP3 : CGColorSpace.sRGB
    let target = TestFixtures.photo(0, colorSpaceName: CGColorSpace.displayP3)
    let source = TestFixtures.photo(1, colorSpaceName: sourceSpace)
    let result = try InnerFaceSwapper.swap(target: target, targetFace: TestFixtures.alignableFace(0, photo: 0, x: 200),
                                           source: source, sourceFace: TestFixtures.alignableFace(1, photo: 1, x: 260),
                                           settings: SwapSettings())
    #expect(result.image.colorSpace?.name as String? == CGColorSpace.displayP3 as String)
    #expect(result.image.width == target.image.width)
    #expect(result.image.height == target.image.height)
  }
}
