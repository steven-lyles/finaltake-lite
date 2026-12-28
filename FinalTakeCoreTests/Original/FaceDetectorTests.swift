import XCTest
import CoreGraphics
@testable import FinalTakeCore

final class FaceDetectorTests: XCTestCase {
    func candidate(_ r: CGRect, _ conf: Float) -> FaceDetector.Candidate {
        let f = DetectedFace(id: -1, photoID: -1, box: r, yawDeg: nil, pitchDeg: nil, rollDeg: nil,
                             captureQuality: nil, leftEye: [], rightEye: [], leftPupil: nil, rightPupil: nil,
                             faceContour: [])
        return .init(face: f, confidence: conf)
    }

    func testTilesCoverImageWithOverlap() {
        let size = CGSize(width: 3000, height: 4000)
        let tiles = FaceDetector.tileRects(size: size, grid: 3, overlap: 0.25)
        XCTAssertEqual(tiles.count, 9)
        let bounds = CGRect(origin: .zero, size: size)
        for t in tiles { XCTAssertTrue(bounds.contains(t)) }
        // Neighboring tiles overlap, so a face on a seam appears whole in at least one tile.
        XCTAssertGreaterThan(tiles[0].intersection(tiles[1]).width, 0)
        XCTAssertGreaterThan(tiles[0].intersection(tiles[3]).height, 0)
        // Together they cover every corner.
        for p in [CGPoint(x: 1, y: 1), CGPoint(x: 2999, y: 3999), CGPoint(x: 1500, y: 2000)] {
            XCTAssertTrue(tiles.contains { $0.contains(p) })
        }
    }

    func testMergeKeepsOneOfEachDuplicateAndDistinctFaces() {
        let a = candidate(CGRect(x: 100, y: 100, width: 80, height: 80), 0.9)
        let aDup = candidate(CGRect(x: 104, y: 98, width: 78, height: 82), 0.7)     // same face from a tile
        let aInner = candidate(CGRect(x: 110, y: 110, width: 50, height: 50), 0.6)  // mostly inside a
        let b = candidate(CGRect(x: 400, y: 120, width: 70, height: 70), 0.8)       // a different face
        let kept = FaceDetector.mergeDuplicates([aDup, b, aInner, a])
        XCTAssertEqual(kept.count, 2)
        XCTAssertTrue(kept.contains { $0.face.box == a.face.box })   // the most confident copy wins
        XCTAssertTrue(kept.contains { $0.face.box == b.face.box })
    }
}
