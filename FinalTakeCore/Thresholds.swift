import Foundation

/// The tunable knobs of the pipeline. Saved to and loaded from `thresholds.json`.
/// Any key missing from the file keeps its default, so old files keep working as knobs are added.
public struct Thresholds: Codable, Equatable, Sendable {
    /// Eye openness (ellipse height / width) at or below which an eye counts as closed.
    public var eyeClosedRatio: Double = 0.15
    /// Eye openness at which an eye counts as fully open (used for the 0...1 eye score).
    public var eyeOpenRatio: Double = 0.25
    /// Largest left/right head turn, in degrees, that still counts as facing the camera.
    public var maxYawDeg: Double = 20
    /// Largest up/down head tilt, in degrees, that still counts as facing the camera.
    public var maxPitchDeg: Double = 20
    /// Largest pupil offset from the eye center (as a fraction of eye width) that still counts as looking at the camera.
    public var maxGazeOffset: Double = 0.15
    /// Lowest Vision face-capture quality (0...1) that counts as acceptable.
    public var minFaceQuality: Double = 0.3
    /// Faces shorter than this fraction of the session's largest face are treated as background (passers-by).
    public var minFaceSizeFraction: Double = 0.35
    /// Longest side, in pixels, that photos are analyzed at. 0 = full resolution (best for small, distant faces).
    public var analysisMaxDimension: Int = 0
    /// Detection tiling: 1 = whole photo only; 2 or 3 = also search a 2×2 or 3×3 grid of overlapping crops
    /// (finds small, distant faces; slower).
    public var detectionTiles: Int = 3
    /// Settings for the inner-face swap (manual and automatic).
    public var swap = SwapSettings()
    /// A donor face may differ from the face it replaces by at most this much in yaw, pitch or roll (degrees).
    public var maxSwapPoseDeltaDeg: Double = 15
    /// Judge: largest alignment error (fraction of face height) accepted for a swap.
    public var maxAlignmentError: Double = 0.03
    /// Judge: largest edge mismatch (mean color difference, 0-255, along the feathered edge) accepted for a swap.
    public var maxEdgeMismatch: Double = 40
    /// Share of the face score given to smiling (0 = ignore smiles). Smiling never makes a face unacceptable.
    public var smileWeight: Double = 0.15
    /// After fixing defects, also swap in a person's clearly better smile from another photo (judged like any swap).
    public var preferSmiles: Bool = true
    /// How much more smiling (0...1 smile score) a donor face must be to justify a smile upgrade.
    public var minSmileGain: Double = 0.25
    /// Largest raw feature-print distance at which two faces can be the same person. 0 = no limit, which lets
    /// strangers in unrelated photos be matched: calibrate on real photos before release (see the app spec).
    public var maxAppearanceDistance: Double = 0

    public init() {}

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        eyeClosedRatio = try c.decodeIfPresent(Double.self, forKey: .eyeClosedRatio) ?? eyeClosedRatio
        eyeOpenRatio = try c.decodeIfPresent(Double.self, forKey: .eyeOpenRatio) ?? eyeOpenRatio
        maxYawDeg = try c.decodeIfPresent(Double.self, forKey: .maxYawDeg) ?? maxYawDeg
        maxPitchDeg = try c.decodeIfPresent(Double.self, forKey: .maxPitchDeg) ?? maxPitchDeg
        maxGazeOffset = try c.decodeIfPresent(Double.self, forKey: .maxGazeOffset) ?? maxGazeOffset
        minFaceQuality = try c.decodeIfPresent(Double.self, forKey: .minFaceQuality) ?? minFaceQuality
        minFaceSizeFraction = try c.decodeIfPresent(Double.self, forKey: .minFaceSizeFraction) ?? minFaceSizeFraction
        analysisMaxDimension = try c.decodeIfPresent(Int.self, forKey: .analysisMaxDimension) ?? analysisMaxDimension
        detectionTiles = try c.decodeIfPresent(Int.self, forKey: .detectionTiles) ?? detectionTiles
        swap = try c.decodeIfPresent(SwapSettings.self, forKey: .swap) ?? swap
        maxSwapPoseDeltaDeg = try c.decodeIfPresent(Double.self, forKey: .maxSwapPoseDeltaDeg) ?? maxSwapPoseDeltaDeg
        maxAlignmentError = try c.decodeIfPresent(Double.self, forKey: .maxAlignmentError) ?? maxAlignmentError
        maxEdgeMismatch = try c.decodeIfPresent(Double.self, forKey: .maxEdgeMismatch) ?? maxEdgeMismatch
        smileWeight = try c.decodeIfPresent(Double.self, forKey: .smileWeight) ?? smileWeight
        preferSmiles = try c.decodeIfPresent(Bool.self, forKey: .preferSmiles) ?? preferSmiles
        minSmileGain = try c.decodeIfPresent(Double.self, forKey: .minSmileGain) ?? minSmileGain
        maxAppearanceDistance = try c.decodeIfPresent(Double.self, forKey: .maxAppearanceDistance) ?? maxAppearanceDistance
    }

    public static func load(from url: URL) throws -> Thresholds {
        try JSONDecoder().decode(Thresholds.self, from: Data(contentsOf: url))
    }

    public func save(to url: URL) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(self).write(to: url, options: .atomic)
    }
}
