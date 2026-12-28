import Foundation
import CoreGraphics

// MARK: - Choose the base photo

/// Which photo to use as the canvas, and why.
public struct BaseDecision: Codable, Sendable {
    public struct Candidate: Codable, Sendable {
        public let photoID: Int
        /// People missing from this photo (person ids).
        public let missing: [Int]
        /// People in this photo whose face isn't acceptable (person ids).
        public let needsFix: [Int]
        public let totalScore: Double
    }

    public let basePhotoID: Int
    /// Every photo, best first.
    public let candidates: [Candidate]
    /// People in the base whose face needs replacing.
    public let needsFix: [Int]
    /// People not in the base at all (only when no photo has everyone).
    public let missing: [Int]
    /// People who need a fix but have no acceptable face anywhere in the session.
    public let unfixable: [Int]
    public let reason: String
}

public enum BaseSelector {
    /// The base-photo rule: prefer photos with everyone in the group, then the fewest faces needing a fix,
    /// then the highest total face score. Returns nil when there is no group: no faces, or (with 3 or more photos)
    /// nobody seen in at least half of them.
    public static func choose(photos: [SessionPhoto], faces: [DetectedFace], scores: [Int: FaceScore],
                              people: PeopleMatch) -> BaseDecision? {
        guard !photos.isEmpty, !people.people.isEmpty else { return nil }
        func acceptable(_ faceID: Int) -> Bool { scores[faceID]?.acceptable == true }
        let group = coreGroup(people: people, photoCount: photos.count)
        // Without a group every photo would look perfect ("no one missing, nothing to fix").
        guard !group.isEmpty else { return nil }

        let cands: [BaseDecision.Candidate] = photos.map { p in
            var missing: [Int] = [], fix: [Int] = [], total = 0.0
            for person in group {
                if let f = person.faceByPhoto[p.id] {
                    total += scores[f]?.score ?? 0
                    if !acceptable(f) { fix.append(person.id) }
                } else {
                    missing.append(person.id)
                }
            }
            return .init(photoID: p.id, missing: missing, needsFix: fix, totalScore: total)
        }
        let ranked = cands.sorted { a, b in
            (a.missing.count, a.needsFix.count, -a.totalScore, a.photoID) < (b.missing.count, b.needsFix.count, -b.totalScore, b.photoID)
        }
        let best = ranked[0]
        let unfixable = best.needsFix.filter { pid in
            guard let person = people.person(pid) else { return true }
            return !person.faceByPhoto.contains { photo, f in photo != best.photoID && acceptable(f) }
        }
        let label: (Int) -> String = { people.person($0)?.label ?? "P?" }
        var reason = "Photo \(best.photoID)"
        let ignored = people.people.filter { p in !group.contains { $0.id == p.id } }
        reason += best.missing.isEmpty ? " has everyone" : " has the most people (missing \(best.missing.map(label).joined(separator: ", ")))"
        reason += best.needsFix.isEmpty ? " and every face is acceptable: no edits needed."
            : " and needs the fewest fixes (\(best.needsFix.map(label).joined(separator: ", ")))."
        if !ignored.isEmpty {
            reason += " Ignored (seen in too few photos): \(ignored.map(\.label).joined(separator: ", "))."
        }
        return BaseDecision(basePhotoID: best.photoID, candidates: ranked, needsFix: best.needsFix,
                            missing: best.missing, unfixable: unfixable, reason: reason)
    }
}

extension BaseSelector {
    /// The people who count as "the group": with 3 or more photos, those seen in at least half of them, so a
    /// passer-by or a stray detection in one photo doesn't decide the base. With 1-2 photos, everyone.
    public static func coreGroup(people: PeopleMatch, photoCount: Int) -> [Person] {
        guard photoCount >= 3 else { return people.people }
        let need = Int((Double(photoCount) / 2).rounded(.up))
        return people.people.filter { $0.faceByPhoto.count >= need }
    }
}

// MARK: - Swap faces and judge

/// One attempted swap and how it fared.
public struct SwapRecord: Codable, Sendable {
    public let personID: Int
    public let label: String
    public let targetFaceID: Int
    public let sourceFaceID: Int
    public let sourcePhotoID: Int
    public let alignmentError: Double
    public let edgeMismatch: Double
    /// Largest of the yaw, pitch and roll differences, degrees.
    public let poseDelta: Double?
    /// Score of the face after the swap, when the judge re-scored it.
    public let newScore: Double?
    public let accepted: Bool
    public let note: String
    /// "fix" (repairing a face that failed a check) or "smile" (upgrading an acceptable face to a better smile).
    public var kind: String = "fix"
}

/// A person who still needs a fix after the swaps.
public struct Unfixed: Codable, Sendable {
    public let personID: Int
    public let label: String
    public let reason: String
}

/// The finished photo plus everything needed to explain it.
public struct FinalTakeResult: @unchecked Sendable {
    public let basePhotoID: Int
    public let image: CGImage
    /// Every swap attempt, in order (rejected ones included when judged).
    public let attempts: [SwapRecord]
    public let unfixed: [Unfixed]
    /// True when the judge checked every swap.
    public let judged: Bool
    /// Plain-language summary for the user ("Improved 2 of 3 faces …").
    public let note: String

    public var accepted: [SwapRecord] { attempts.filter(\.accepted) }
}

public enum FinalTakeBuilder {
    /// Builds the final photo from the base. For each person needing a fix, tries their acceptable faces from other
    /// photos (best score first, pose close enough). Without `judge`, the first eligible donor is used.
    /// With `judge`, each swap is checked (alignment error, edge mismatch, and the swapped face is re-detected and
    /// re-scored); a failing swap is discarded and the next donor tried; if none passes, the person keeps their
    /// original face and is reported.
    public static func build(photos: [SessionPhoto], faces: [DetectedFace], scores: [Int: FaceScore],
                             people: PeopleMatch, decision: BaseDecision, thresholds t: Thresholds,
                             judge: Bool) throws -> FinalTakeResult {
        guard let base = photos.first(where: { $0.id == decision.basePhotoID }) else { throw SwapError.renderFailed }
        let faceByID = Dictionary(uniqueKeysWithValues: faces.map { ($0.id, $0) })
        let maxFaceHeight = faces.filter { scores[$0.id]?.status != .background }.map(\.box.height).max() ?? 0
        var current = base
        var attempts: [SwapRecord] = []
        var unfixed: [Unfixed] = []

        /// Tries donors in order until one passes (or, unjudged, the first). Returns the last problem when none pass.
        func trySwaps(pid: Int, label: String, target: DetectedFace, donors: [DetectedFace], kind: String) throws -> String? {
            var lastProblem = "no swap attempted"
            for donor in donors {
                try Task.checkCancellation()
                guard let sp = photos.first(where: { $0.id == donor.photoID }) else { continue }
                // A clear change of expression (a smile for a neutral face, or the reverse) needs the larger mask.
                var settings = t.swap
                let smileChange = abs((scores[donor.id]?.smile ?? 0) - (scores[target.id]?.smile ?? 0))
                if smileChange >= t.minSmileGain {
                    settings.maskExpand = max(settings.maskExpand, settings.expressionMaskExpand)
                    settings.includeChin = true
                }
                let r: SwapResult
                do {
                    r = try InnerFaceSwapper.swap(target: current, targetFace: target, source: sp, sourceFace: donor,
                                                  settings: settings)
                } catch let error as SwapError {
                    // One face that can't be aligned or drawn must not fail the whole photo: try the next donor.
                    lastProblem = error.localizedDescription
                    continue
                }
                var problems: [String] = []
                var newScore: Double? = nil
                if judge {
                    if r.alignmentError > t.maxAlignmentError {
                        problems.append(String(format: "alignment error %.3f > %.3f", r.alignmentError, t.maxAlignmentError))
                    }
                    if r.edgeMismatch > t.maxEdgeMismatch {
                        problems.append(String(format: "edge mismatch %.1f > %.1f", r.edgeMismatch, t.maxEdgeMismatch))
                    }
                    if let sc = try rescore(r.image, box: target.box, maxFaceHeight: maxFaceHeight, thresholds: t) {
                        newScore = sc.score
                        if !sc.acceptable { problems.append("swapped face fails: " + sc.reasons.joined(separator: "; ")) }
                    } else {
                        problems.append("no face found after the swap")
                    }
                }
                let ok = problems.isEmpty
                var rec = SwapRecord(personID: pid, label: label, targetFaceID: target.id,
                                     sourceFaceID: donor.id, sourcePhotoID: donor.photoID,
                                     alignmentError: r.alignmentError, edgeMismatch: r.edgeMismatch,
                                     poseDelta: poseDelta(target, donor), newScore: newScore, accepted: ok,
                                     note: ok ? (judge ? "passed the judge" : "applied (not judged)")
                                              : problems.joined(separator: "; "))
                rec.kind = kind
                attempts.append(rec)
                if ok {
                    current = current.with(image: r.image)
                    return nil
                }
                lastProblem = problems.joined(separator: "; ")
            }
            return lastProblem
        }

        // 1. Fix faces that fail a check: best acceptable donor first.
        for pid in decision.needsFix {
            guard let person = people.person(pid), let targetID = person.faceByPhoto[base.id],
                  let target = faceByID[targetID] else { continue }
            let all = person.faceByPhoto.filter { $0.key != base.id }.compactMap { faceByID[$0.value] }
                .filter { scores[$0.id]?.acceptable == true }
                .sorted { (scores[$0.id]?.score ?? 0) > (scores[$1.id]?.score ?? 0) }
            guard !all.isEmpty else {
                unfixed.append(.init(personID: pid, label: person.label, reason: "no acceptable face in another photo"))
                continue
            }
            let donors = all.filter { (poseDelta(target, $0) ?? 0) <= t.maxSwapPoseDeltaDeg }
            guard !donors.isEmpty else {
                let best = all.compactMap { poseDelta(target, $0) }.min() ?? 0
                unfixed.append(.init(personID: pid, label: person.label,
                                     reason: String(format: "moved too much: closest pose differs by %.0f°", best)))
                continue
            }
            if let problem = try trySwaps(pid: pid, label: person.label, target: target, donors: donors, kind: "fix") {
                unfixed.append(.init(personID: pid, label: person.label, reason: "every swap was rejected (\(problem))"))
            }
        }

        // 2. Smile upgrades: an acceptable face in the base gets a clearly better smile from another photo.
        var smileUpgrades: [String] = []
        if t.preferSmiles {
            for person in BaseSelector.coreGroup(people: people, photoCount: photos.count)
            where !decision.needsFix.contains(person.id) {
                guard let targetID = person.faceByPhoto[base.id], let target = faceByID[targetID],
                      let ts = scores[targetID], ts.acceptable else { continue }
                let baseSmile = ts.smile ?? 0
                let donors = person.faceByPhoto.filter { $0.key != base.id }.compactMap { faceByID[$0.value] }
                    .filter { d in
                        guard let ds = scores[d.id], ds.acceptable else { return false }
                        return (ds.smile ?? 0) >= baseSmile + t.minSmileGain
                            && (poseDelta(target, d) ?? 0) <= t.maxSwapPoseDeltaDeg
                    }
                    .sorted { (scores[$0.id]?.smile ?? 0) > (scores[$1.id]?.smile ?? 0) }
                guard !donors.isEmpty else { continue }
                if try trySwaps(pid: person.id, label: person.label, target: target, donors: donors, kind: "smile") == nil {
                    smileUpgrades.append(person.label)
                }
            }
        }

        for pid in decision.missing {
            unfixed.append(.init(personID: pid, label: people.person(pid)?.label ?? "P?", reason: "not in the base photo"))
        }

        let fixedCount = attempts.filter { $0.accepted && $0.kind == "fix" }.count
        let note = summary(decision: decision, people: people, fixedCount: fixedCount, unfixed: unfixed,
                           judged: judge, smileUpgrades: smileUpgrades)
        return FinalTakeResult(basePhotoID: base.id, image: current.image, attempts: attempts, unfixed: unfixed,
                               judged: judge, note: note)
    }

    /// Largest yaw/pitch/roll difference between two faces (nil if pose is unknown).
    static func poseDelta(_ a: DetectedFace, _ b: DetectedFace) -> Double? {
        let pairs = [(a.yawDeg, b.yawDeg), (a.pitchDeg, b.pitchDeg), (a.rollDeg, b.rollDeg)]
        let ds = pairs.compactMap { x, y -> Double? in
            guard let x, let y else { return nil }
            return abs(x - y)
        }
        return ds.max()
    }

    /// Re-detects the face near `box` in an edited image and scores it.
    static func rescore(_ image: CGImage, box: CGRect, maxFaceHeight: CGFloat, thresholds: Thresholds) throws -> FaceScore? {
        let bounds = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        let crop = box.insetBy(dx: -box.width * 0.8, dy: -box.height * 0.8).intersection(bounds).integral
        guard let c = image.cropping(to: crop) else { return nil }
        let cands = try FaceDetector.detectRegion(c, offset: crop.origin)
        func iou(_ r: CGRect) -> CGFloat {
            let i = r.intersection(box)
            guard !i.isNull else { return 0 }
            return (i.width * i.height) / (r.width * r.height + box.width * box.height - i.width * i.height)
        }
        guard let best = cands.max(by: { iou($0.face.box) < iou($1.face.box) }), iou(best.face.box) > 0.3 else {
            return nil
        }
        return FaceScorer.score(face: best.face, maxFaceHeight: maxFaceHeight, thresholds: thresholds)
    }

    static func summary(decision: BaseDecision, people: PeopleMatch, fixedCount: Int, unfixed: [Unfixed],
                        judged: Bool, smileUpgrades: [String] = []) -> String {
        let base = "Photo \(decision.basePhotoID)"
        let smiles = smileUpgrades.isEmpty ? "" : " Used a better smile for \(smileUpgrades.joined(separator: ", "))."
        if decision.needsFix.isEmpty && decision.missing.isEmpty {
            return smileUpgrades.isEmpty ? "\(base): everyone looks good. No edits needed."
                : "\(base): everyone looks good." + smiles + (judged ? "" : " Not judged yet: run Judge to check the swaps.")
        }
        var s = ""
        let need = decision.needsFix.count
        if need > 0 {
            s = fixedCount == need ? "\(base): improved all \(need) face\(need == 1 ? "" : "s") that needed it."
                : "\(base): improved \(fixedCount) of \(need) faces that needed it."
        } else {
            s = "\(base): every face present is acceptable."
        }
        let notes = unfixed.map { "\($0.label) \($0.reason)" }
        if !notes.isEmpty { s += " Not fixed: " + notes.joined(separator: "; ") + "." }
        s += smiles
        if !judged && (fixedCount > 0 || !smileUpgrades.isEmpty) { s += " Not judged yet: run Judge to check the swaps." }
        return s
    }
}

extension FinalTakeResult {
    public struct Report: Codable {
        public let basePhotoID: Int
        public let judged: Bool
        public let note: String
        public let attempts: [SwapRecord]
        public let unfixed: [Unfixed]
        public let decision: BaseDecision
        public let thresholds: Thresholds
    }

    /// Writes `outputRoot/<dataset>/final_take.png` and `final_take.json`.
    @discardableResult
    public func save(dataset: String, outputRoot: URL, decision: BaseDecision, thresholds: Thresholds) throws -> URL {
        let dir = outputRoot.appendingPathComponent(dataset, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let png = dir.appendingPathComponent("final_take.png")
        try Annotator.writePNG(image, to: png)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(Report(basePhotoID: basePhotoID, judged: judged, note: note, attempts: attempts,
                              unfixed: unfixed, decision: decision, thresholds: thresholds))
            .write(to: dir.appendingPathComponent("final_take.json"), options: .atomic)
        return png
    }
}
