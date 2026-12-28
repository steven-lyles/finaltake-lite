import XCTest
import CoreGraphics
@testable import FinalTakeCore

final class SmileTests: XCTestCase {
    /// An outer-lip outline 50 px wide centered at (100, 100), with the corners raised by `lift` px
    /// (top-left coordinates: raised = smaller y). Positive lift = corners up, as in a smile.
    func lips(lift: CGFloat, halfHeight: CGFloat = 6, rotation: CGFloat = 0) -> [CGPoint] {
        var pts: [CGPoint] = []
        for i in 0..<16 {
            let a = 2 * CGFloat.pi * CGFloat(i) / 16
            let x = 25 * cos(a)
            var y = halfHeight * sin(a)
            y -= lift * (x / 25) * (x / 25)          // corners (|x| = 25) move up by `lift`
            let rx = x * cos(rotation) - y * sin(rotation), ry = x * sin(rotation) + y * cos(rotation)
            pts.append(CGPoint(x: 100 + rx, y: 100 + ry))
        }
        return pts
    }

    func testCornerLiftSign() throws {
        let smile = try XCTUnwrap(FaceScorer.smileGeometry(outer: lips(lift: 8), inner: [], faceWidth: 120))
        let flat = try XCTUnwrap(FaceScorer.smileGeometry(outer: lips(lift: 0), inner: [], faceWidth: 120))
        let frown = try XCTUnwrap(FaceScorer.smileGeometry(outer: lips(lift: -8), inner: [], faceWidth: 120))
        XCTAssertGreaterThan(smile.lift, flat.lift)
        XCTAssertGreaterThan(flat.lift, frown.lift)
        XCTAssertGreaterThan(smile.lift, 0.05)
    }

    func testLiftIgnoresHeadRoll() throws {
        let upright = try XCTUnwrap(FaceScorer.smileGeometry(outer: lips(lift: 8), inner: [], faceWidth: 120))
        let tilted = try XCTUnwrap(FaceScorer.smileGeometry(outer: lips(lift: 8, rotation: 0.3), inner: [], faceWidth: 120))
        XCTAssertEqual(upright.lift, tilted.lift, accuracy: 0.01)
    }

    func face(lift: CGFloat, ciSmile: Bool?) -> DetectedFace {
        DetectedFace(id: 0, photoID: 0, box: CGRect(x: 0, y: 0, width: 120, height: 150), yawDeg: 0, pitchDeg: 0,
                     rollDeg: 0, captureQuality: 0.8, leftEye: [], rightEye: [], leftPupil: nil, rightPupil: nil,
                     faceContour: [], outerLips: lips(lift: lift), ciSmile: ciSmile)
    }

    func testSmileScoreOrdersFacesAndUsesCoreImageFlag() throws {
        let smiling = try XCTUnwrap(FaceScorer.smileScore(face(lift: 10, ciSmile: true)))
        let neutral = try XCTUnwrap(FaceScorer.smileScore(face(lift: 0, ciSmile: false)))
        XCTAssertGreaterThan(smiling, 0.5)
        XCTAssertLessThan(neutral, 0.2)
        // The flag alone (no lips) still gives a usable value.
        let noLips = DetectedFace(id: 1, photoID: 0, box: .zero, yawDeg: nil, pitchDeg: nil, rollDeg: nil,
                                  captureQuality: nil, leftEye: [], rightEye: [], leftPupil: nil, rightPupil: nil,
                                  faceContour: [], ciSmile: true)
        XCTAssertEqual(FaceScorer.smileScore(noLips), 0.7)
    }

    func testSmileRaisesScoreButNotAcceptability() {
        var t = Thresholds()
        t.smileWeight = 0.3
        let eye: [CGPoint] = (0..<32).map { i in
            let a = 2 * Double.pi * Double(i) / 32
            return CGPoint(x: 5 * cos(a), y: 1.5 * sin(a))
        }
        func scored(lift: CGFloat, ci: Bool) -> FaceScore {
            let f = DetectedFace(id: 0, photoID: 0, box: CGRect(x: 0, y: 0, width: 120, height: 150), yawDeg: 0,
                                 pitchDeg: 0, rollDeg: 0, captureQuality: 0.8, leftEye: eye, rightEye: eye,
                                 leftPupil: .zero, rightPupil: .zero, faceContour: [], outerLips: lips(lift: lift),
                                 ciSmile: ci)
            return FaceScorer.score(face: f, maxFaceHeight: 150, thresholds: t)
        }
        let smiling = scored(lift: 10, ci: true), neutral = scored(lift: 0, ci: false)
        XCTAssertTrue(smiling.acceptable)
        XCTAssertTrue(neutral.acceptable)            // a neutral face is not a defect
        XCTAssertTrue(smiling.smiling)
        XCTAssertFalse(neutral.smiling)
        XCTAssertGreaterThan(smiling.score, neutral.score)
    }

    func testSummaryMentionsSmileUpgrades() {
        let d = BaseDecision(basePhotoID: 3, candidates: [], needsFix: [], missing: [], unfixable: [], reason: "")
        let people = PeopleMatch(people: [], referencePhotoID: 3, personOfFace: [:])
        let note = FinalTakeBuilder.summary(decision: d, people: people, fixedCount: 0, unfixed: [], judged: true,
                                            smileUpgrades: ["P2"])
        XCTAssertEqual(note, "Photo 3: everyone looks good. Used a better smile for P2.")
    }

    func testNewThresholdKeysDecodeWithDefaults() throws {
        let t = try JSONDecoder().decode(Thresholds.self, from: Data(#"{"preferSmiles": false}"#.utf8))
        XCTAssertFalse(t.preferSmiles)
        XCTAssertEqual(t.minSmileGain, Thresholds().minSmileGain)
        XCTAssertEqual(t.maxEdgeMismatch, 35)
    }
}

final class ExpressionMaskTests: XCTestCase {
    func testExpressionMaskSettingDecodesWithDefault() throws {
        let t = try JSONDecoder().decode(Thresholds.self, from: Data(#"{"swap": {"maskExpand": 0.1}}"#.utf8))
        XCTAssertEqual(t.swap.maskExpand, 0.1)
        XCTAssertEqual(t.swap.expressionMaskExpand, 0.30)
    }
}
