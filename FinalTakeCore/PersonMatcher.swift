import Foundation
import CoreGraphics
import Vision

/// One person in the session, with their face in each photo where they were found.
public struct Person: Identifiable, Codable, Sendable {
    public let id: Int
    /// Short label shown in the app: P1, P2, ... (left to right in the reference photo).
    public let label: String
    /// photoID -> faceID
    public var faceByPhoto: [Int: Int]
}

/// The result of matching faces to people across the session.
public struct PeopleMatch: Codable, Sendable {
    public let people: [Person]
    /// The photo used as the starting point (the one with the most faces).
    public let referencePhotoID: Int
    /// faceID -> personID, for faces that belong to someone in the group (background faces are left out).
    public let personOfFace: [Int: Int]
    /// faceID -> raw feature-print distance from the person's exemplar face (reference faces have no entry).
    /// Logged so `Thresholds.maxAppearanceDistance` can be calibrated on real photos.
    public var appearanceDistanceByFace: [Int: Double] = [:]

    public func person(_ id: Int) -> Person? { people.first { $0.id == id } }
    public func faceID(person: Int, photo: Int) -> Int? { self.person(person)?.faceByPhoto[photo] }
}

public enum PersonMatcher {
    /// Matches faces across photos.
    ///
    /// Photos of one moment can still be framed differently (a crop, a zoom, a step to the side), so positions are
    /// first mapped into the reference photo's frame: for each photo we estimate the similarity transform (shift,
    /// scale, small rotation) that best lines its faces up with the reference faces, trying every pair of
    /// appearance-matched faces as a hypothesis and keeping the one that lines up the most faces. Then each face is
    /// assigned by position (in face heights) plus appearance (Vision feature print of the face crop).
    /// `maxCost` is the largest combined distance accepted as "same person". Its appearance part is relative to the
    /// photo, so on its own it can pair strangers; `maxAppearanceDistance` (0 = off) is the absolute limit.
    public static func match(photos: [SessionPhoto], faces: [DetectedFace], scores: [Int: FaceScore],
                             maxCost: Double = 2.5, maxAppearanceDistance: Double = 0) throws -> PeopleMatch {
        let prints = try featurePrints(photos: photos, faces: faces.filter { scores[$0.id]?.status != .background })
        return try match(photos: photos, faces: faces, scores: scores, maxCost: maxCost,
                         maxAppearanceDistance: maxAppearanceDistance) { first, second in
            guard let a = prints[first], let b = prints[second] else { return nil }
            var d: Float = 0
            return (try? a.computeDistance(&d, to: b)) != nil ? Double(d) : nil
        }
    }

    /// The matching itself, with the appearance distance between two faces (by face id) supplied by the caller, so it
    /// can be tested without Vision.
    static func match(photos: [SessionPhoto], faces: [DetectedFace], scores: [Int: FaceScore],
                      maxCost: Double, maxAppearanceDistance: Double,
                      distance: (Int, Int) -> Double?) throws -> PeopleMatch {
        let groupFaces = faces.filter { scores[$0.id]?.status != .background }
        let byPhoto = Dictionary(grouping: groupFaces, by: \.photoID)
        guard let ref = photos.max(by: { (byPhoto[$0.id]?.count ?? 0, -$0.id) < (byPhoto[$1.id]?.count ?? 0, -$1.id) })
        else { return PeopleMatch(people: [], referencePhotoID: 0, personOfFace: [:]) }

        let refFaces = (byPhoto[ref.id] ?? []).sorted { $0.box.midX < $1.box.midX }
        var people = refFaces.enumerated().map { i, f in Person(id: i, label: "P\(i + 1)", faceByPhoto: [ref.id: f.id]) }
        // Per person: an exemplar face (for appearance) and a center and face height in reference-photo pixels.
        var exemplar: [Int: DetectedFace] = [:]
        var center: [Int: CGPoint] = [:]
        var height: [Int: CGFloat] = [:]
        var matchedDistance: [Int: Double] = [:]
        for (person, f) in zip(people, refFaces) {
            exemplar[person.id] = f; center[person.id] = CGPoint(x: f.box.midX, y: f.box.midY); height[person.id] = f.box.height
        }

        for p in photos where p.id != ref.id {
            try Task.checkCancellation()
            let pf = byPhoto[p.id] ?? []
            guard !pf.isEmpty else { continue }

            // Appearance distances, normalized by their median so they're on a scale near 1.
            var appRaw: [String: Double] = [:]
            for person in people {
                guard let e = exemplar[person.id] else { continue }
                for f in pf {
                    if let d = distance(e.id, f.id) { appRaw["\(person.id)-\(f.id)"] = d }
                }
            }
            let appScale = max(median(Array(appRaw.values)), 1e-6)
            func app(_ person: Int, _ face: Int) -> Double { appRaw["\(person)-\(face)"].map { $0 / appScale } ?? 1 }

            // Hypotheses for the frame transform (this photo -> reference): from every two appearance-plausible pairs,
            // plus "same normalized position" as a fallback.
            let ids: [Int] = people.map(\.id).filter { center[$0] != nil }
            var plausible: [(pid: Int, face: DetectedFace, d: Double)] = []
            for pid in ids {
                for f in pf {
                    let d = app(pid, f.id)
                    if d < 1.0 { plausible.append((pid, f, d)) }
                }
            }
            plausible.sort { $0.d < $1.d }
            let pl = Array(plausible.prefix(12))
            let fallback = CGAffineTransform(scaleX: ref.size.width / p.size.width, y: ref.size.height / p.size.height)
            var hypotheses: [CGAffineTransform] = [fallback]
            for i in pl.indices {
                for j in (i + 1)..<pl.count {
                    let a = pl[i], b = pl[j]
                    guard a.pid != b.pid, a.face.id != b.face.id,
                          let ca = center[a.pid], let cb = center[b.pid] else { continue }
                    let t = InnerFaceSwapper.similarityFit(from: [mid(a.face.box), mid(b.face.box)], to: [ca, cb])
                    let s = scaleOf(t)
                    if s > 0.33 && s < 3 { hypotheses.append(t) }
                }
            }

            // Cost of assigning face f to person under transform t.
            typealias Match = (pid: Int, face: DetectedFace, cost: Double)
            func cost(_ pid: Int, _ f: DetectedFace, _ t: CGAffineTransform) -> Double {
                guard let target = center[pid] else { return .infinity }
                if maxAppearanceDistance > 0, let raw = appRaw["\(pid)-\(f.id)"], raw > maxAppearanceDistance {
                    return .infinity   // too different to be the same person, wherever they are
                }
                let c = mid(f.box).applying(t)
                let h: CGFloat = max(height[pid] ?? f.box.height, 1)
                let pos = Double(hypot(c.x - target.x, c.y - target.y) / h)
                let scaled: CGFloat = max(f.box.height * scaleOf(t), 1)
                let size = abs(log(Double(scaled / h)))   // face size consistency
                return pos + size + 0.5 * app(pid, f.id)
            }
            func assign(_ t: CGAffineTransform) -> [Match] {
                var pairs: [Match] = []
                for pid in ids { for f in pf { pairs.append((pid, f, cost(pid, f, t))) } }
                pairs.sort { $0.cost < $1.cost }
                var out: [Match] = []
                var usedP = Set<Int>(), usedF = Set<Int>()
                for m in pairs where m.cost <= maxCost && !usedP.contains(m.pid) && !usedF.contains(m.face.id) {
                    usedP.insert(m.pid); usedF.insert(m.face.id); out.append(m)
                }
                return out
            }
            var bestT = fallback
            var bestA: [Match] = []
            var bestCost = Double.infinity
            for t in hypotheses {
                let a = assign(t)
                let total = a.reduce(0.0) { $0 + $1.cost }
                if a.count > bestA.count || (a.count == bestA.count && total < bestCost) {
                    bestT = t; bestA = a; bestCost = total
                }
            }
            let best = (t: bestT, a: bestA)

            var usedFaces = Set<Int>()
            for m in best.a {
                usedFaces.insert(m.face.id)
                matchedDistance[m.face.id] = appRaw["\(m.pid)-\(m.face.id)"]
                if let i = people.firstIndex(where: { $0.id == m.pid }) { people[i].faceByPhoto[p.id] = m.face.id }
            }
            // Faces nobody claimed are new people (not in the reference photo); remember where they'd be in its frame.
            for f in pf where !usedFaces.contains(f.id) {
                let id = people.count
                people.append(Person(id: id, label: "P\(id + 1)", faceByPhoto: [p.id: f.id]))
                exemplar[id] = f
                center[id] = mid(f.box).applying(best.t)
                height[id] = f.box.height * scaleOf(best.t)
            }
        }
        var personOfFace: [Int: Int] = [:]
        for person in people { for (_, f) in person.faceByPhoto { personOfFace[f] = person.id } }
        return PeopleMatch(people: people, referencePhotoID: ref.id, personOfFace: personOfFace,
                           appearanceDistanceByFace: matchedDistance)
    }

    static func mid(_ r: CGRect) -> CGPoint { CGPoint(x: r.midX, y: r.midY) }
    static func scaleOf(_ t: CGAffineTransform) -> CGFloat { sqrt(t.a * t.a + t.b * t.b) }

    /// Feature print of each face crop (face box enlarged by 30%).
    static func featurePrints(photos: [SessionPhoto], faces: [DetectedFace]) throws -> [Int: VNFeaturePrintObservation] {
        var out: [Int: VNFeaturePrintObservation] = [:]
        for f in faces {
            guard let p = photos.first(where: { $0.id == f.photoID }) else { continue }
            let r = f.box.insetBy(dx: -f.box.width * 0.15, dy: -f.box.height * 0.15)
                .intersection(CGRect(origin: .zero, size: p.size)).integral
            guard let crop = p.image.cropping(to: r) else { continue }
            let req = VNGenerateImageFeaturePrintRequest()
            try VNImageRequestHandler(cgImage: crop, orientation: .up, options: [:]).perform([req])
            if let obs = req.results?.first as? VNFeaturePrintObservation { out[f.id] = obs }
        }
        return out
    }

    static func median(_ v: [Double]) -> Double {
        guard !v.isEmpty else { return 0 }
        let s = v.sorted()
        return s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    }
}
