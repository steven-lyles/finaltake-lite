import Foundation

/// The pipeline steps, in order. Steps marked unavailable are planned for later milestones.
public enum PipelineStep: Int, CaseIterable, Comparable, Sendable {
    case load, detect, score, match, chooseBase, swap, judge

    public var title: String {
        switch self {
        case .load: return "Load"
        case .detect: return "Detect faces"
        case .score: return "Score faces"
        case .match: return "Match people"
        case .chooseBase: return "Choose base"
        case .swap: return "Swap faces"
        case .judge: return "Judge"
        }
    }

    /// What the step is for, shown as a tooltip and in reports.
    public var purpose: String {
        switch self {
        case .load: return "Read the session's photos, upright and downscaled for analysis."
        case .detect: return "Find every face with landmarks, head pose and capture quality."
        case .score: return "Rate each face: eyes open, facing and looking at the camera, quality."
        case .match: return "Work out which faces are the same person across photos (P1, P2, …)."
        case .chooseBase: return "Pick the photo with everyone in the group, needing the fewest fixes, best total score."
        case .swap: return "Give each person who needs it their best face from another photo (pose close enough)."
        case .judge: return "Re-check every swap; try the next donor or undo it if it fails; write the summary."
        }
    }

    /// Implemented steps (all of them now; kept so future steps can be added greyed out).
    public var isAvailable: Bool { true }

    public static func < (a: PipelineStep, b: PipelineStep) -> Bool { a.rawValue < b.rawValue }
}
