import XCTest
import CoreGraphics
@testable import FinalTakeCore

final class FaceScorerTests: XCTestCase {
    /// Points on an ellipse of the given width and height, centered at the origin.
    func ellipse(w: Double, h: Double, n: Int = 16, rotation: Double = 0) -> [CGPoint] {
        (0..<n).map { i in
            let a = 2 * Double.pi * Double(i) / Double(n)
            let x = w / 2 * cos(a), y = h / 2 * sin(a)
            return CGPoint(x: x * cos(rotation) - y * sin(rotation), y: x * sin(rotation) + y * cos(rotation))
        }
    }

    func testEyeOpennessMatchesEllipseRatio() throws {
        let open = try XCTUnwrap(FaceScorer.eyeOpenness(ellipse(w: 10, h: 3, n: 64)))
        XCTAssertEqual(open, 0.3, accuracy: 0.01)
        let closed = try XCTUnwrap(FaceScorer.eyeOpenness(ellipse(w: 10, h: 0.8, n: 64)))
        XCTAssertEqual(closed, 0.08, accuracy: 0.01)
    }

    func testEyeOpennessIgnoresHeadRoll() throws {
        let tilted = try XCTUnwrap(FaceScorer.eyeOpenness(ellipse(w: 10, h: 3, n: 64, rotation: 0.4)))
        XCTAssertEqual(tilted, 0.3, accuracy: 0.01)
    }

    func testGazeOffsetCenteredAndShifted() throws {
        let eye = ellipse(w: 10, h: 3, n: 32)
        XCTAssertEqual(try XCTUnwrap(FaceScorer.gazeOffset(eye: eye, pupil: .zero)), 0, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(FaceScorer.gazeOffset(eye: eye, pupil: CGPoint(x: 2, y: 0))), 0.2, accuracy: 1e-3)
    }

    func makeFace(id: Int, height: CGFloat, eyeH: Double, yaw: Double = 0, quality: Double = 0.8) -> DetectedFace {
        let eye = ellipse(w: 10, h: eyeH, n: 32)
        return DetectedFace(id: id, photoID: 0, box: CGRect(x: 0, y: 0, width: height, height: height),
                            yawDeg: yaw, pitchDeg: 0, rollDeg: 0, captureQuality: quality,
                            leftEye: eye, rightEye: eye, leftPupil: .zero, rightPupil: .zero, faceContour: [])
    }

    func testVerdicts() throws {
        let t = Thresholds()
        let faces = [makeFace(id: 0, height: 200, eyeH: 3),            // good
                     makeFace(id: 1, height: 200, eyeH: 0.8),          // eyes closed
                     makeFace(id: 2, height: 200, eyeH: 3, yaw: 35),   // head turned
                     makeFace(id: 3, height: 40, eyeH: 3)]             // background
        let s = FaceScorer.score(faces: faces, thresholds: t)
        XCTAssertEqual(s[0]?.status, .good)
        XCTAssertTrue(s[0]!.reasons.isEmpty)
        XCTAssertFalse(s[1]!.eyesOpen)
        XCTAssertNotEqual(s[1]?.status, .good)
        XCTAssertFalse(s[2]!.facingCamera)
        XCTAssertEqual(s[3]?.status, .background)
        XCTAssertGreaterThan(s[0]!.score, s[1]!.score)
    }

    func testThresholdsPartialFileKeepsDefaults() throws {
        let t = try JSONDecoder().decode(Thresholds.self, from: Data(#"{"maxYawDeg": 12}"#.utf8))
        XCTAssertEqual(t.maxYawDeg, 12)
        XCTAssertEqual(t.eyeClosedRatio, Thresholds().eyeClosedRatio)
    }
}
