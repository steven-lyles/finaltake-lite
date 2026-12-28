import CoreGraphics
import Foundation
@testable import FinalTakeCore

/// Made-up photos and faces, so these tests need neither Vision nor real pictures.
enum TestFixtures {
  static let photoSize = CGSize(width: 1200, height: 800)

  static func image(size: CGSize = photoSize, colorSpaceName: CFString = CGColorSpace.sRGB,
                    gray: CGFloat = 0.5) -> CGImage {
    let context = CGContext(data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: colorSpaceName)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(red: gray, green: gray, blue: gray, alpha: 1)
    context.fill(CGRect(origin: .zero, size: size))
    return context.makeImage()!
  }

  static func photo(_ id: Int, colorSpaceName: CFString = CGColorSpace.sRGB) -> SessionPhoto {
    SessionPhoto(id: id, name: "photo-\(id)", image: image(colorSpaceName: colorSpaceName), captureDate: nil)
  }

  /// A face with no landmarks, which the swapper can't align.
  static func face(_ id: Int, photo: Int, x: CGFloat, y: CGFloat = 300, height: CGFloat = 100) -> DetectedFace {
    DetectedFace(id: id, photoID: photo, box: CGRect(x: x, y: y, width: height, height: height),
                 yawDeg: 0, pitchDeg: 0, rollDeg: 0, captureQuality: 0.8, leftEye: [], rightEye: [],
                 leftPupil: nil, rightPupil: nil, faceContour: [])
  }

  /// A face with enough landmarks to align and mask.
  static func alignableFace(_ id: Int, photo: Int, x: CGFloat, y: CGFloat = 300) -> DetectedFace {
    let points = [(20, 25), (80, 25), (25, 40), (75, 40), (50, 55), (45, 65), (55, 65), (30, 80), (70, 80)]
      .map { CGPoint(x: x + CGFloat($0.0), y: y + CGFloat($0.1)) }
    return DetectedFace(id: id, photoID: photo, box: CGRect(x: x, y: y, width: 100, height: 100),
                        yawDeg: 0, pitchDeg: 0, rollDeg: 0, captureQuality: 0.8, leftEye: [], rightEye: [],
                        leftPupil: nil, rightPupil: nil, faceContour: [], innerFace: points)
  }

  static func score(_ faceID: Int, acceptable: Bool = true, value: Double = 0.8) -> FaceScore {
    FaceScore(faceID: faceID, leftEyeOpenness: 0.3, rightEyeOpenness: 0.3, gazeOffset: 0, eyesOpen: acceptable,
              facingCamera: true, lookingAtCamera: true, qualityOK: true, isBackground: false,
              acceptable: acceptable, score: value, status: acceptable ? .good : .poor,
              reasons: acceptable ? [] : ["eyes closed"])
  }

  static func scores(_ values: [FaceScore]) -> [Int: FaceScore] {
    Dictionary(uniqueKeysWithValues: values.map { ($0.faceID, $0) })
  }

  /// People given as `[photoID: faceID]`, one dictionary per person.
  static func people(_ facesByPhoto: [[Int: Int]]) -> PeopleMatch {
    let people = facesByPhoto.enumerated().map { Person(id: $0.offset, label: "P\($0.offset + 1)", faceByPhoto: $0.element) }
    return PeopleMatch(people: people, referencePhotoID: 0, personOfFace: [:])
  }
}
