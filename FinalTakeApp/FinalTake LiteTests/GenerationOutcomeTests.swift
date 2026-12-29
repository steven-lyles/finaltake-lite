import CoreGraphics
import FinalTakeCore
import Testing
@testable import FinalTake_Lite

/// Every row of the outcomes table (spec, Outcomes and messages), using hand-made outputs and errors.
/// The engine never runs here.
struct GenerationOutcomeTests {
  /// A 1 x 1 pixel image: the outcome rules never look at the picture.
  private func output(_ outcome: FinalTakeOutput.Outcome) -> FinalTakeOutput {
    let context = CGContext(data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
    return FinalTakeOutput(image: context!.makeImage()!, baseImageID: "base", outcome: outcome,
                           improvedFaceCount: 1, unimprovedFaceCount: 0)
  }

  @Test func improvedOpensFinalTake() {
    #expect(GenerationOutcome.resolve(.success(output(.improved))) == .showFinalTake)
  }

  @Test func alreadyBestShowsAnAlert() {
    let expected = "Good news: everyone already looks their best in one of these photos. It's marked with a star. There's nothing to fix."
    // The alert names the engine's base photo, so Home can mark it with a star.
    #expect(GenerationOutcome.resolve(.success(output(.alreadyBest))) == .showAlert(expected, markingPhoto: "base"))
  }

  @Test func couldNotImproveShowsAnAlert() {
    let expected = "We couldn't improve these photos. Try a few more shots taken close together."
    #expect(GenerationOutcome.resolve(.success(output(.couldNotImprove))) == .showAlert(expected))
  }

  @Test func notEnoughImagesShowsAnAlert() {
    let result = GenerationOutcome.resolve(.failure(.notEnoughImages(minimum: 2)))
    #expect(result == .showAlert("Add at least 2 photos to create a Final Take."))
  }

  @Test func tooManyImagesShowsAnAlert() {
    #expect(GenerationOutcome.resolve(.failure(.tooManyImages(maximum: 10))) == .showAlert("Use up to 10 photos."))
  }

  @Test func noFacesDetectedShowsAnAlert() {
    #expect(GenerationOutcome.resolve(.failure(.noFacesDetected))
            == .showAlert("We couldn't find any faces in these photos."))
  }

  @Test func scenesDoNotMatchShowsAnAlert() {
    let expected = "These don't look like photos of the same group. Try photos taken together."
    #expect(GenerationOutcome.resolve(.failure(.scenesDoNotMatch)) == .showAlert(expected))
  }

  @Test func imageLoadFailedShowsAnAlert() {
    let expected = "One of your photos couldn't be loaded. Check your connection or remove it, then try again."
    #expect(GenerationOutcome.resolve(.failure(.imageLoadFailed(id: "photo"))) == .showAlert(expected))
  }

  @Test func cancelledReturnsHomeWithoutAnAlert() {
    #expect(GenerationOutcome.resolve(.failure(.cancelled)) == .returnHome)
  }

  @Test func internalFailureShowsAGenericAlertWithoutTheDetails() {
    let result = GenerationOutcome.resolve(.failure(.internalFailure("P2 moved too much")))
    #expect(result == .showAlert("Something went wrong creating your Final Take. Please try again."))
  }
}
