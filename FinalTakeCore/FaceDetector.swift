import Foundation
import CoreGraphics
import CoreImage
import Vision

/// A face found by Vision. All points and boxes are in the analysis image's pixels, top-left origin.
public struct DetectedFace: Identifiable, Codable, Sendable {
    /// Unique within the session.
    public let id: Int
    public let photoID: Int
    public let box: CGRect
    public let yawDeg: Double?
    public let pitchDeg: Double?
    public let rollDeg: Double?
    /// Vision face-capture quality, 0...1 (blur, lighting, pose). Comparable within a session.
    public let captureQuality: Double?
    public let leftEye: [CGPoint]
    public let rightEye: [CGPoint]
    public let leftPupil: CGPoint?
    public let rightPupil: CGPoint?
    public let faceContour: [CGPoint]
    /// Inner-face landmarks in a fixed order: eyebrows, eyes, nose, nose crest, outer lips.
    /// Used for the swap mask and, when two faces have the same count, for point-to-point alignment.
    public let innerFace: [CGPoint]
    /// Centers of the left eye, right eye, nose and mouth: a fallback for alignment.
    public let anchors: [CGPoint]
    /// Mouth outline (outer and inner lips), for the smile measure.
    public let outerLips: [CGPoint]
    public let innerLips: [CGPoint]
    /// Core Image's smile flag for this face (CIDetector), when it could evaluate the face.
    public let ciSmile: Bool?

    public init(id: Int, photoID: Int, box: CGRect, yawDeg: Double?, pitchDeg: Double?, rollDeg: Double?,
                captureQuality: Double?, leftEye: [CGPoint], rightEye: [CGPoint], leftPupil: CGPoint?,
                rightPupil: CGPoint?, faceContour: [CGPoint], innerFace: [CGPoint] = [], anchors: [CGPoint] = [],
                outerLips: [CGPoint] = [], innerLips: [CGPoint] = [], ciSmile: Bool? = nil) {
        self.id = id; self.photoID = photoID; self.box = box
        self.yawDeg = yawDeg; self.pitchDeg = pitchDeg; self.rollDeg = rollDeg
        self.captureQuality = captureQuality
        self.leftEye = leftEye; self.rightEye = rightEye; self.leftPupil = leftPupil; self.rightPupil = rightPupil
        self.faceContour = faceContour; self.innerFace = innerFace; self.anchors = anchors
        self.outerLips = outerLips; self.innerLips = innerLips; self.ciSmile = ciSmile
    }

    /// The same face with a new id and photo (and, optionally, a smile flag).
    func with(id: Int, photoID: Int, ciSmile newSmile: Bool?? = nil) -> DetectedFace {
        DetectedFace(id: id, photoID: photoID, box: box, yawDeg: yawDeg, pitchDeg: pitchDeg, rollDeg: rollDeg,
                     captureQuality: captureQuality, leftEye: leftEye, rightEye: rightEye,
                     leftPupil: leftPupil, rightPupil: rightPupil, faceContour: faceContour,
                     innerFace: innerFace, anchors: anchors, outerLips: outerLips, innerLips: innerLips,
                     ciSmile: newSmile ?? ciSmile)
    }
}

public enum FaceDetector {
    /// Detects faces with landmarks, head pose and capture quality in one photo.
    /// Face ids start at `startID` so ids stay unique across the session.
    ///
    /// Vision analyzes each image at its own internal working size, so small, distant faces can be missed no matter
    /// how many pixels we pass in. With `tiles` > 1 we also run detection on a tiles×tiles grid of overlapping crops
    /// (each face is then larger relative to the frame) and merge duplicates found in more than one pass.
    public static func detect(in photo: SessionPhoto, startID: Int, tiles: Int = 1) throws -> [DetectedFace] {
        var candidates = try detectRegion(photo.image, offset: .zero)
        if tiles > 1 {
            for crop in tileRects(size: photo.size, grid: tiles, overlap: 0.25) {
                guard let img = photo.image.cropping(to: crop) else { continue }
                candidates += try detectRegion(img, offset: crop.origin)
            }
        }
        let kept = mergeDuplicates(candidates)
            .sorted { ($0.face.box.minX, $0.face.box.minY) < ($1.face.box.minX, $1.face.box.minY) }  // left to right
        return kept.enumerated().map { i, c in
            c.face.with(id: startID + i, photoID: photo.id, ciSmile: .some(smileFlag(photo.image, box: c.face.box)))
        }
    }

    /// Core Image's smile detector on a crop around one face (a crop, so small faces are large enough to judge).
    static func smileFlag(_ image: CGImage, box: CGRect) -> Bool? {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let crop = box.insetBy(dx: -box.width * 0.5, dy: -box.height * 0.5).intersection(bounds).integral
        guard let c = image.cropping(to: crop),
              let detector = CIDetector(ofType: CIDetectorTypeFace, context: nil,
                                        options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]) else { return nil }
        let features = detector.features(in: CIImage(cgImage: c), options: [CIDetectorSmile: true])
            .compactMap { $0 as? CIFaceFeature }
        guard let f = features.max(by: { $0.bounds.width < $1.bounds.width }) else { return nil }
        return f.hasSmile
    }

    /// Detects faces in every photo; ids are sequential across the session.
    public static func detectAll(_ photos: [SessionPhoto], tiles: Int = 1) throws -> [DetectedFace] {
        var all: [DetectedFace] = []
        for p in photos {
            all += try detect(in: p, startID: all.count, tiles: tiles)
        }
        return all
    }

    // MARK: - One region (whole photo or a tile)

    struct Candidate {
        let face: DetectedFace
        let confidence: Float
    }

    /// Runs Vision on one image region; geometry is shifted by `offset` back into whole-photo coordinates.
    static func detectRegion(_ image: CGImage, offset: CGPoint) throws -> [Candidate] {
        let handler = VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])
        let landmarksRequest = VNDetectFaceLandmarksRequest()
        try handler.perform([landmarksRequest])
        let observations = landmarksRequest.results ?? []
        guard !observations.isEmpty else { return [] }

        let qualityRequest = VNDetectFaceCaptureQualityRequest()
        qualityRequest.inputFaceObservations = observations
        try handler.perform([qualityRequest])
        let qualityObs = qualityRequest.results ?? []

        let size = CGSize(width: image.width, height: image.height)
        func shift(_ p: CGPoint) -> CGPoint { CGPoint(x: p.x + offset.x, y: p.y + offset.y) }
        return observations.map { obs in
            let lm = obs.landmarks
            let regions: [VNFaceLandmarkRegion2D?] = [lm?.leftEyebrow, lm?.rightEyebrow, lm?.leftEye, lm?.rightEye,
                                                       lm?.nose, lm?.noseCrest, lm?.outerLips]
            let inner = regions.flatMap { points($0, size) }.map(shift)
            let anchors = [lm?.leftEye, lm?.rightEye, lm?.nose, lm?.outerLips].compactMap { r -> CGPoint? in
                let p = points(r, size)
                guard !p.isEmpty else { return nil }
                return shift(CGPoint(x: p.map(\.x).reduce(0, +) / CGFloat(p.count),
                                     y: p.map(\.y).reduce(0, +) / CGFloat(p.count)))
            }
            let face = DetectedFace(
                id: -1, photoID: -1,
                box: topLeftRect(obs.boundingBox, size).offsetBy(dx: offset.x, dy: offset.y),
                yawDeg: obs.yaw.map { $0.doubleValue * 180 / .pi },
                pitchDeg: obs.pitch.map { $0.doubleValue * 180 / .pi },
                rollDeg: obs.roll.map { $0.doubleValue * 180 / .pi },
                captureQuality: nearestQuality(to: obs.boundingBox, in: qualityObs),
                leftEye: points(lm?.leftEye, size).map(shift),
                rightEye: points(lm?.rightEye, size).map(shift),
                leftPupil: points(lm?.leftPupil, size).first.map(shift),
                rightPupil: points(lm?.rightPupil, size).first.map(shift),
                faceContour: points(lm?.faceContour, size).map(shift),
                innerFace: inner,
                anchors: anchors.count == 4 ? anchors : [],
                outerLips: points(lm?.outerLips, size).map(shift),
                innerLips: points(lm?.innerLips, size).map(shift)
            )
            return Candidate(face: face, confidence: obs.confidence)
        }
    }

    /// A grid×grid set of crops covering the image, each enlarged by `overlap` so faces on a seam appear whole in one.
    static func tileRects(size: CGSize, grid: Int, overlap: CGFloat) -> [CGRect] {
        let tw = size.width / CGFloat(grid), th = size.height / CGFloat(grid)
        let bounds = CGRect(origin: .zero, size: size)
        var out: [CGRect] = []
        for r in 0..<grid {
            for c in 0..<grid {
                let base = CGRect(x: CGFloat(c) * tw, y: CGFloat(r) * th, width: tw, height: th)
                out.append(base.insetBy(dx: -tw * overlap / 2, dy: -th * overlap / 2).intersection(bounds).integral)
            }
        }
        return out
    }

    /// Greedy duplicate removal: keep the most confident detection, drop others that overlap it substantially
    /// (intersection over union above 0.3, or most of the smaller box inside the larger).
    static func mergeDuplicates(_ cands: [Candidate]) -> [Candidate] {
        var kept: [Candidate] = []
        for c in cands.sorted(by: { $0.confidence > $1.confidence }) {
            let dup = kept.contains { k in
                let i = k.face.box.intersection(c.face.box)
                guard !i.isNull, i.width > 0, i.height > 0 else { return false }
                let inter = i.width * i.height
                let a = k.face.box.width * k.face.box.height, b = c.face.box.width * c.face.box.height
                return inter / (a + b - inter) > 0.3 || inter / min(a, b) > 0.6
            }
            if !dup { kept.append(c) }
        }
        return kept
    }

    // MARK: - Helpers

    /// Vision normalized rect (bottom-left origin) -> pixel rect with top-left origin.
    static func topLeftRect(_ normalized: CGRect, _ size: CGSize) -> CGRect {
        let r = VNImageRectForNormalizedRect(normalized, Int(size.width), Int(size.height))
        return CGRect(x: r.minX, y: size.height - r.maxY, width: r.width, height: r.height)
    }

    static func points(_ region: VNFaceLandmarkRegion2D?, _ size: CGSize) -> [CGPoint] {
        guard let region else { return [] }
        return region.pointsInImage(imageSize: size).map { CGPoint(x: $0.x, y: size.height - $0.y) }
    }

    /// Quality observations may be new objects, so match them to faces by bounding-box center.
    static func nearestQuality(to box: CGRect, in obs: [VNFaceObservation]) -> Double? {
        let c = CGPoint(x: box.midX, y: box.midY)
        let best = obs.min { a, b in
            hypot(a.boundingBox.midX - c.x, a.boundingBox.midY - c.y) <
                hypot(b.boundingBox.midX - c.x, b.boundingBox.midY - c.y)
        }
        return best?.faceCaptureQuality.map(Double.init)
    }
}
