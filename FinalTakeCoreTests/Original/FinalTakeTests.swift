import XCTest
import CoreGraphics
@testable import FinalTakeCore

final class FinalTakeTests: XCTestCase {
    /// A blank photo (BaseSelector only needs ids).
    func photo(_ id: Int) -> SessionPhoto {
        let ctx = CGContext(data: nil, width: 8, height: 8, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        return SessionPhoto(id: id, url: URL(fileURLWithPath: "/tmp/p\(id).jpg"), image: ctx.makeImage()!,
                            originalPixelSize: CGSize(width: 8, height: 8), captureDate: nil)
    }

    func score(_ faceID: Int, ok: Bool, _ s: Double) -> FaceScore {
        FaceScore(faceID: faceID, leftEyeOpenness: nil, rightEyeOpenness: nil, gazeOffset: nil, eyesOpen: ok,
                  facingCamera: true, lookingAtCamera: true, qualityOK: true, isBackground: false, acceptable: ok,
                  score: s, status: ok ? .good : .poor, reasons: ok ? [] : ["eyes closed"])
    }

    /// 3 photos, 3 people. Faces are numbered photo*10 + person.
    func scenario(missingInPhoto2: Bool = false, extraPersonOnlyInPhoto0: Bool = false)
        -> ([SessionPhoto], [Int: FaceScore], PeopleMatch) {
        let photos = (0..<3).map(photo)
        var people: [Person] = []
        var scores: [Int: FaceScore] = [:]
        // Photo 0: P1 bad.  Photo 1: P1 and P3 bad.  Photo 2: all good (P2 missing if requested).
        let bad: Set<Int> = [0, 10, 12]
        for pid in 0..<3 {
            var map: [Int: Int] = [:]
            for p in 0..<3 {
                if missingInPhoto2 && p == 2 && pid == 1 { continue }
                let f = p * 10 + pid
                map[p] = f
                scores[f] = score(f, ok: !bad.contains(f), bad.contains(f) ? 0.3 : 0.8)
            }
            people.append(Person(id: pid, label: "P\(pid + 1)", faceByPhoto: map))
        }
        if extraPersonOnlyInPhoto0 {
            people.append(Person(id: 3, label: "P4", faceByPhoto: [0: 99]))
            scores[99] = score(99, ok: true, 0.9)
        }
        var pof: [Int: Int] = [:]
        for p in people { for (_, f) in p.faceByPhoto { pof[f] = p.id } }
        return (photos, scores, PeopleMatch(people: people, referencePhotoID: 0, personOfFace: pof))
    }

    func testPicksPhotoWithEveryoneAndFewestFixes() throws {
        let (photos, scores, people) = scenario()
        let d = try XCTUnwrap(BaseSelector.choose(photos: photos, faces: [], scores: scores, people: people))
        XCTAssertEqual(d.basePhotoID, 2)          // everyone present, nobody needs fixing
        XCTAssertTrue(d.needsFix.isEmpty)
        XCTAssertTrue(d.reason.contains("no edits needed"))
    }

    func testPrefersEveryonePresentOverFewerFixes() throws {
        // Photo 2 is the cleanest but misses P2, so photo 0 (everyone, one fix) wins.
        let (photos, scores, people) = scenario(missingInPhoto2: true)
        let d = try XCTUnwrap(BaseSelector.choose(photos: photos, faces: [], scores: scores, people: people))
        XCTAssertEqual(d.basePhotoID, 0)
        XCTAssertEqual(d.needsFix, [0])
        XCTAssertTrue(d.unfixable.isEmpty)        // P1 has a good face in photo 2
    }

    func testOnePhotoStrangerDoesNotDecideTheBase() throws {
        let (photos, scores, people) = scenario(extraPersonOnlyInPhoto0: true)
        XCTAssertEqual(BaseSelector.coreGroup(people: people, photoCount: 3).count, 3)
        let d = try XCTUnwrap(BaseSelector.choose(photos: photos, faces: [], scores: scores, people: people))
        XCTAssertEqual(d.basePhotoID, 2)
        XCTAssertTrue(d.reason.contains("Ignored"))
    }

    func testPoseDeltaAndSummary() {
        func face(_ yaw: Double?) -> DetectedFace {
            DetectedFace(id: 0, photoID: 0, box: .zero, yawDeg: yaw, pitchDeg: 0, rollDeg: 5, captureQuality: nil,
                         leftEye: [], rightEye: [], leftPupil: nil, rightPupil: nil, faceContour: [])
        }
        XCTAssertEqual(FinalTakeBuilder.poseDelta(face(0), face(45)), 45)
        XCTAssertEqual(FinalTakeBuilder.poseDelta(face(nil), face(45)), 0)   // only known angles count

        let d = BaseDecision(basePhotoID: 1, candidates: [], needsFix: [0, 2], missing: [], unfixable: [2], reason: "")
        let people = PeopleMatch(people: [Person(id: 0, label: "P1", faceByPhoto: [:]),
                                          Person(id: 2, label: "P3", faceByPhoto: [:])],
                                 referencePhotoID: 1, personOfFace: [:])
        let note = FinalTakeBuilder.summary(decision: d, people: people, fixedCount: 1,
                                            unfixed: [Unfixed(personID: 2, label: "P3", reason: "moved too much")],
                                            judged: true)
        XCTAssertTrue(note.contains("improved 1 of 2"))
        XCTAssertTrue(note.contains("P3 moved too much"))
    }
}
