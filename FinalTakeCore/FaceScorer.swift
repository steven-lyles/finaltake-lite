import Foundation
import CoreGraphics

/// How one face rates against the thresholds.
public struct FaceScore: Codable, Sendable {
    public enum Status: String, Codable, Sendable {
        case good          // acceptable on every check
        case fair          // fails a check but scores reasonably
        case poor          // fails and scores low
        case background    // too small relative to the main group; ignored
    }

    public let faceID: Int
    /// Eye openness, ellipse height / width (about 0.25-0.35 open, under ~0.12 closed).
    public let leftEyeOpenness: Double?
    public let rightEyeOpenness: Double?
    /// Average pupil offset from the eye center, as a fraction of eye width (0 = centered).
    public let gazeOffset: Double?
    public let eyesOpen: Bool
    public let facingCamera: Bool
    public let lookingAtCamera: Bool
    public let qualityOK: Bool
    public let isBackground: Bool
    public let acceptable: Bool
    /// Overall 0...1: the core checks (40% eyes, 25% head pose, 15% gaze, 20% quality) blended with the smile
    /// score by `Thresholds.smileWeight`.
    public let score: Double
    public let status: Status
    /// Plain-language problems, empty when acceptable.
    public let reasons: [String]
    /// Smile score 0...1 (mouth-corner lift, mouth width, mouth opening, plus Core Image's smile flag), when measurable.
    public var smile: Double? = nil
    /// Smile score at or above 0.5.
    public var smiling: Bool = false
}

public enum FaceScorer {
    /// Scores every face. Background faces are decided relative to the largest face in the session.
    public static func score(faces: [DetectedFace], thresholds t: Thresholds) -> [Int: FaceScore] {
        let maxHeight = faces.map(\.box.height).max() ?? 0
        var out: [Int: FaceScore] = [:]
        for f in faces {
            out[f.id] = score(face: f, maxFaceHeight: maxHeight, thresholds: t)
        }
        return out
    }

    public static func score(face f: DetectedFace, maxFaceHeight: CGFloat, thresholds t: Thresholds) -> FaceScore {
        var reasons: [String] = []
        let isBackground = maxFaceHeight > 0 && f.box.height < CGFloat(t.minFaceSizeFraction) * maxFaceHeight

        // Eyes
        let lo = eyeOpenness(f.leftEye)
        let ro = eyeOpenness(f.rightEye)
        let opens = [lo, ro].compactMap { $0 }
        let minOpen = opens.min()
        let eyesOpen: Bool
        let eyeScore: Double
        if let m = minOpen {
            eyesOpen = m > t.eyeClosedRatio
            eyeScore = clamp((m - t.eyeClosedRatio) / max(t.eyeOpenRatio - t.eyeClosedRatio, 1e-6))
            if !eyesOpen { reasons.append(String(format: "eyes closed (%.2f ≤ %.2f)", m, t.eyeClosedRatio)) }
        } else {
            eyesOpen = false
            eyeScore = 0.5
            reasons.append("no eye landmarks")
        }

        // Head pose
        let yaw = abs(f.yawDeg ?? 0), pitch = abs(f.pitchDeg ?? 0)
        let facingCamera = yaw <= t.maxYawDeg && pitch <= t.maxPitchDeg
        let poseRatio = max(yaw / max(t.maxYawDeg, 1e-6), pitch / max(t.maxPitchDeg, 1e-6))
        let poseScore = clamp(1 - 0.5 * poseRatio)   // 1 facing, 0.5 at the limit, 0 at twice the limit
        if yaw > t.maxYawDeg { reasons.append(String(format: "head turned (yaw %.0f°)", f.yawDeg ?? 0)) }
        if pitch > t.maxPitchDeg { reasons.append(String(format: "head tilted (pitch %.0f°)", f.pitchDeg ?? 0)) }

        // Gaze (Vision's pupil estimate can be coarse; tune maxGazeOffset on real photos)
        let offsets = [gazeOffset(eye: f.leftEye, pupil: f.leftPupil),
                       gazeOffset(eye: f.rightEye, pupil: f.rightPupil)].compactMap { $0 }
        let gaze = offsets.isEmpty ? nil : offsets.reduce(0, +) / Double(offsets.count)
        let lookingAtCamera = (gaze ?? 0) <= t.maxGazeOffset
        let gazeScore = gaze.map { clamp(1 - $0 / max(2 * t.maxGazeOffset, 1e-6)) } ?? 0.5
        if let g = gaze, !lookingAtCamera { reasons.append(String(format: "looking away (gaze %.2f)", g)) }

        // Quality
        let q = f.captureQuality
        let qualityOK = (q ?? 1) >= t.minFaceQuality
        if let q, !qualityOK { reasons.append(String(format: "low quality (%.2f)", q)) }

        let core = 0.40 * eyeScore + 0.25 * poseScore + 0.15 * gazeScore + 0.20 * (q ?? 0.5)
        // Smile adds to the score but never decides acceptability: a neutral face is not a defect.
        let smile = smileScore(f)
        let w = smile == nil ? 0 : clamp(t.smileWeight)
        let score = (1 - w) * core + w * (smile ?? 0)
        let acceptable = !isBackground && eyesOpen && facingCamera && lookingAtCamera && qualityOK
        let status: FaceScore.Status = isBackground ? .background : acceptable ? .good : score >= 0.5 ? .fair : .poor
        if isBackground { reasons = ["background face (small)"] }

        return FaceScore(faceID: f.id, leftEyeOpenness: lo, rightEyeOpenness: ro, gazeOffset: gaze,
                         eyesOpen: eyesOpen, facingCamera: facingCamera, lookingAtCamera: lookingAtCamera,
                         qualityOK: qualityOK, isBackground: isBackground, acceptable: acceptable,
                         score: score, status: status, reasons: acceptable ? [] : reasons,
                         smile: smile, smiling: (smile ?? 0) >= 0.5)
    }

    /// Smile score 0...1 from the mouth landmarks, nudged by Core Image's smile flag when available.
    /// Geometry (independent of head roll):
    /// - corner lift: how far the lip outline's center sits below the line joining the mouth corners, as a fraction
    ///   of mouth width (corners pulled up in a smile → positive);
    /// - mouth width relative to face width (smiles widen the mouth);
    /// - mouth opening (inner-lip area relative to width², a smile showing teeth).
    public static func smileScore(_ f: DetectedFace) -> Double? {
        guard let geo = smileGeometry(outer: f.outerLips, inner: f.innerLips, faceWidth: f.box.width) else {
            return f.ciSmile.map { $0 ? 0.7 : 0.2 }
        }
        let g = 0.5 * clamp((geo.lift - 0.02) / 0.10)
            + 0.3 * clamp((geo.widthRatio - 0.36) / 0.12)
            + 0.2 * clamp(geo.opening / 0.15)
        switch f.ciSmile {
        case true?: return 0.5 + 0.5 * g
        case false?: return 0.7 * g
        case nil: return g
        }
    }

    public struct SmileGeometry { public let lift: Double, widthRatio: Double, opening: Double }

    public static func smileGeometry(outer: [CGPoint], inner: [CGPoint], faceWidth: CGFloat) -> SmileGeometry? {
        guard outer.count >= 4, faceWidth > 0 else { return nil }
        // Mouth corners: the farthest-apart pair of outline points.
        var a = outer[0], b = outer[1], best: CGFloat = -1
        for i in outer.indices { for j in (i + 1)..<outer.count {
            let d = hypot(outer[i].x - outer[j].x, outer[i].y - outer[j].y)
            if d > best { best = d; a = outer[i]; b = outer[j] }
        } }
        guard best > 0 else { return nil }
        if a.x > b.x { swap(&a, &b) }   // a = left corner, b = right corner
        let cx = outer.map(\.x).reduce(0, +) / CGFloat(outer.count)
        let cy = outer.map(\.y).reduce(0, +) / CGFloat(outer.count)
        // Signed distance of the centroid from the corner line; +ve = centroid below the line (top-left coordinates).
        let ux = (b.x - a.x) / best, uy = (b.y - a.y) / best
        let below = (cx - a.x) * (-uy) + (cy - a.y) * ux
        let opening = inner.count >= 3 ? Double(polygonArea(inner) / (best * best)) : 0
        return SmileGeometry(lift: Double(below / best), widthRatio: Double(best / faceWidth), opening: opening)
    }

    /// Eye openness from the eye outline: treat it as an ellipse with the outline's area and width,
    /// so height = 4·area / (π·width), and return height / width. Independent of point count and head roll.
    public static func eyeOpenness(_ pts: [CGPoint]) -> Double? {
        guard pts.count >= 3 else { return nil }
        let w = maxPairDistance(pts)
        guard w > 0 else { return nil }
        let h = 4 * polygonArea(pts) / (.pi * w)
        return Double(h / w)
    }

    /// Distance of the pupil from the eye outline's centroid, as a fraction of eye width.
    public static func gazeOffset(eye: [CGPoint], pupil: CGPoint?) -> Double? {
        guard let pupil, eye.count >= 3 else { return nil }
        let w = maxPairDistance(eye)
        guard w > 0 else { return nil }
        let cx = eye.map(\.x).reduce(0, +) / CGFloat(eye.count)
        let cy = eye.map(\.y).reduce(0, +) / CGFloat(eye.count)
        return Double(hypot(pupil.x - cx, pupil.y - cy) / w)
    }

    static func polygonArea(_ p: [CGPoint]) -> CGFloat {
        var a: CGFloat = 0
        for i in p.indices {
            let j = (i + 1) % p.count
            a += p[i].x * p[j].y - p[j].x * p[i].y
        }
        return abs(a) / 2
    }

    static func maxPairDistance(_ p: [CGPoint]) -> CGFloat {
        var best: CGFloat = 0
        for i in p.indices { for j in (i + 1)..<p.count { best = max(best, hypot(p[i].x - p[j].x, p[i].y - p[j].y)) } }
        return best
    }

    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
}
