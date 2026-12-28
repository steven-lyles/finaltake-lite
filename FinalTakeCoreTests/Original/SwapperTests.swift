import XCTest
import CoreGraphics
@testable import FinalTakeCore

final class SwapperTests: XCTestCase {
    func testSimilarityFitRecoversKnownTransform() {
        // Rotate 10°, scale 1.3, shift (40, -25).
        let a = 1.3 * cos(10 * CGFloat.pi / 180), b = 1.3 * sin(10 * CGFloat.pi / 180)
        let truth = CGAffineTransform(a: a, b: b, c: -b, d: a, tx: 40, ty: -25)
        let src = [CGPoint(x: 10, y: 20), CGPoint(x: 80, y: 25), CGPoint(x: 45, y: 70), CGPoint(x: 30, y: 95),
                   CGPoint(x: 70, y: 90)]
        let dst = src.map { $0.applying(truth) }
        let fit = InnerFaceSwapper.similarityFit(from: src, to: dst)
        XCTAssertEqual(fit.a, truth.a, accuracy: 1e-9)
        XCTAssertEqual(fit.b, truth.b, accuracy: 1e-9)
        XCTAssertEqual(fit.tx, truth.tx, accuracy: 1e-6)
        XCTAssertEqual(fit.ty, truth.ty, accuracy: 1e-6)
        XCTAssertEqual(InnerFaceSwapper.rmsError(fit, src, dst), 0, accuracy: 1e-6)
    }

    func testConvexHullDropsInteriorPoints() {
        let pts = [CGPoint(x: 0, y: 0), CGPoint(x: 10, y: 0), CGPoint(x: 10, y: 10), CGPoint(x: 0, y: 10),
                   CGPoint(x: 5, y: 5), CGPoint(x: 3, y: 7)]
        let hull = InnerFaceSwapper.convexHull(pts)
        XCTAssertEqual(hull.count, 4)
        XCTAssertFalse(hull.contains(CGPoint(x: 5, y: 5)))
    }

    func testSwapSettingsPartialDecode() throws {
        let t = try JSONDecoder().decode(Thresholds.self, from: Data(#"{"swap": {"feather": 0.1}}"#.utf8))
        XCTAssertEqual(t.swap.feather, 0.1)
        XCTAssertEqual(t.swap.maskExpand, SwapSettings().maskExpand)
        XCTAssertTrue(t.swap.colorMatch)
    }
}
