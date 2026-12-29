import CoreGraphics
import Foundation
import ImageIO

/// One photo handed to the engine.
public struct FinalTakeInput: @unchecked Sendable {
  /// Longest side, in pixels, that photos are decoded at by `init(id:imageData:captureDate:)`.
  /// All photos stay in memory during a run: ten at this size need about 500 MB, while ten 24 MP photos at full
  /// size need about 1 GB, enough for iOS to end the app.
  public static let maximumPixelDimension = 4096

  /// The caller's identifier, for example `PHAsset.localIdentifier`.
  public let id: String
  /// The decoded photo, already upright.
  public let image: CGImage
  public let captureDate: Date?

  public init(id: String, image: CGImage, captureDate: Date? = nil) {
    self.id = id
    self.image = image
    self.captureDate = captureDate
  }

  /// Decodes a photo file (HEIC, JPEG, PNG, TIFF): applies its orientation and limits its size.
  /// Uses the capture date stored in the file when none is given.
  public init(id: String, imageData: Data, captureDate: Date? = nil) throws {
    guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
          let photo = SessionLoader.decode(source, maxDimension: Self.maximumPixelDimension) else {
      throw FinalTakeError.imageLoadFailed(id: id)
    }
    self.init(id: id, image: photo.image, captureDate: captureDate ?? photo.captureDate)
  }
}

/// One face of one person in one photo, as the engine matched it. For debug logs only.
public struct FaceMatch: Sendable, Equatable {
  /// The person's label in the engine's logs: P1, P2, ...
  public let personLabel: String
  /// The `FinalTakeInput.id` of the photo the face is in.
  public let imageID: String
  /// Raw feature-print distance from the person's first face, or nil for that first face itself.
  public let distance: Double?

  public init(personLabel: String, imageID: String, distance: Double?) {
    self.personLabel = personLabel
    self.imageID = imageID
    self.distance = distance
  }
}

/// What the engine made, and what to tell the user about it.
public struct FinalTakeOutput: @unchecked Sendable {
  public enum Outcome: Sendable, Equatable {
    /// At least one face was replaced.
    case improved
    /// The base photo already has everyone at their best, so `image` is that photo unchanged.
    case alreadyBest
    /// Some faces needed work but none could be replaced, so `image` is the base photo unchanged.
    case couldNotImprove
  }

  public let image: CGImage
  /// The `FinalTakeInput.id` of the photo used as the base.
  public let baseImageID: String
  public let outcome: Outcome
  /// Faces replaced, including better smiles.
  public let improvedFaceCount: Int
  /// Faces in the base photo that needed work and still do.
  public let unimprovedFaceCount: Int
  /// People in the group who are not in the base photo.
  public let missingPersonCount: Int
  /// Raw feature-print distance of every face match, smallest first. Used in debug builds to calibrate
  /// `Thresholds.maxAppearanceDistance`.
  public let matchDistances: [Double]
  /// Which face of which person is in which photo, with its distance. Used in debug builds to see which matches
  /// the larger distances belong to.
  public let matches: [FaceMatch]
  /// Every swap attempt and measurement, for debug logs. The engine always fills it in. Its `note` is not written for users.
  public let details: FinalTakeResult?

  public init(image: CGImage, baseImageID: String, outcome: Outcome, improvedFaceCount: Int,
              unimprovedFaceCount: Int, missingPersonCount: Int = 0, matchDistances: [Double] = [],
              matches: [FaceMatch] = [], details: FinalTakeResult? = nil) {
    self.image = image
    self.baseImageID = baseImageID
    self.outcome = outcome
    self.improvedFaceCount = improvedFaceCount
    self.unimprovedFaceCount = unimprovedFaceCount
    self.missingPersonCount = missingPersonCount
    self.matchDistances = matchDistances
    self.matches = matches
    self.details = details
  }
}

public enum FinalTakeError: Error, Equatable, Sendable {
  case notEnoughImages(minimum: Int)
  case tooManyImages(maximum: Int)
  case imageLoadFailed(id: String)
  case noFacesDetected
  /// Nobody could be recognized in enough of the photos to call them one group.
  case scenesDoNotMatch
  case cancelled
  /// Anything unexpected. The text is for logs, not for users.
  case internalFailure(String)
}
