import Foundation
import CoreGraphics
import CoreImage

/// Settings for an inner-face swap. Sizes are fractions of the target face's height, so they scale with the face.
public struct SwapSettings: Codable, Equatable, Sendable {
    /// Grow the inner-face mask outward from its center by this fraction (0 = tight around brows, eyes, nose, lips).
    public var maskExpand: Double = 0.15
    /// Feather (blur) width of the mask edge.
    public var feather: Double = 0.06
    /// Adjust the source face's brightness and color to match the target around the face.
    public var colorMatch: Bool = true
    /// Mask growth used instead when the expression changes clearly (e.g. a smile replacing a neutral face):
    /// a smile also lifts the cheeks, which a tight mask would leave neutral.
    public var expressionMaskExpand: Double = 0.30
    /// Extend the mask down over the chin (jawline landmarks below the mouth). Used for expression changes: a smile
    /// drops the jaw slightly, so the donor's mouth and chin should travel together.
    public var includeChin: Bool = false

    public init() {}

    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        maskExpand = try c.decodeIfPresent(Double.self, forKey: .maskExpand) ?? maskExpand
        feather = try c.decodeIfPresent(Double.self, forKey: .feather) ?? feather
        colorMatch = try c.decodeIfPresent(Bool.self, forKey: .colorMatch) ?? colorMatch
        expressionMaskExpand = try c.decodeIfPresent(Double.self, forKey: .expressionMaskExpand) ?? expressionMaskExpand
        includeChin = try c.decodeIfPresent(Bool.self, forKey: .includeChin) ?? includeChin
    }
}

/// The outcome of one swap, with measurements that help judge it.
public struct SwapResult: @unchecked Sendable {
    public let targetPhotoID: Int
    public let targetFaceID: Int
    public let sourceFaceID: Int
    public let settings: SwapSettings
    /// The full target photo with the swapped inner face.
    public let image: CGImage
    /// Region around the face (target-photo pixels, top-left origin), for a zoomed view.
    public let focusRect: CGRect
    /// The mask outline before feathering, for display.
    public let maskOutline: [CGPoint]
    /// Leftover landmark misfit after alignment, as a fraction of face height (high = poses or expressions differ).
    public let alignmentError: Double
    /// How the alignment was fitted: "inner landmarks (n points)" or "4 anchors".
    public let alignmentMethod: String
    /// Absolute differences in head pose between the faces, in degrees (nil when unknown).
    public let yawDelta: Double?
    public let pitchDelta: Double?
    public let rollDelta: Double?
    /// Mean color difference (0-255) between the placed face and the original along the feathered edge.
    /// A rough seam score: low means the edge should be hard to see.
    public let edgeMismatch: Double
    /// Per-channel gain and offset applied by color matching (identity when off).
    public let colorGain: [Double]
    public let colorBias: [Double]
}

public enum SwapError: Error, LocalizedError {
    case missingLandmarks
    case sameFace
    case renderFailed

    public var errorDescription: String? {
        switch self {
        case .missingLandmarks: return "One of the faces has too few landmarks to align."
        case .sameFace: return "Pick two different faces."
        case .renderFailed: return "The swap could not be rendered."
        }
    }
}

extension SwapResult {
    /// The measurements, for saving next to the image.
    public struct Metrics: Codable {
        public let targetPhotoID: Int, targetFaceID: Int, sourceFaceID: Int
        public let settings: SwapSettings
        public let alignmentError: Double, alignmentMethod: String
        public let yawDelta: Double?, pitchDelta: Double?, rollDelta: Double?
        public let edgeMismatch: Double, colorGain: [Double], colorBias: [Double]
    }

    public var metrics: Metrics {
        Metrics(targetPhotoID: targetPhotoID, targetFaceID: targetFaceID, sourceFaceID: sourceFaceID,
                settings: settings, alignmentError: alignmentError, alignmentMethod: alignmentMethod,
                yawDelta: yawDelta, pitchDelta: pitchDelta, rollDelta: rollDelta,
                edgeMismatch: edgeMismatch, colorGain: colorGain, colorBias: colorBias)
    }

    /// Writes `outputRoot/<dataset>/manual_swaps/target<T>_from<S>.png` plus a `.json` with the measurements.
    @discardableResult
    public func save(dataset: String, outputRoot: URL) throws -> URL {
        let dir = outputRoot.appendingPathComponent(dataset, isDirectory: true)
            .appendingPathComponent("manual_swaps", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let base = "target\(targetFaceID)_from\(sourceFaceID)"
        let png = dir.appendingPathComponent(base + ".png")
        try Annotator.writePNG(image, to: png)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(metrics).write(to: dir.appendingPathComponent(base + ".json"), options: .atomic)
        return png
    }
}

public enum InnerFaceSwapper {
    /// Places the source face's inner region (brows, eyes, nose, mouth) onto the target face.
    public static func swap(target: SessionPhoto, targetFace: DetectedFace,
                            source: SessionPhoto, sourceFace: DetectedFace,
                            settings: SwapSettings) throws -> SwapResult {
        guard targetFace.id != sourceFace.id else { throw SwapError.sameFace }

        // 1. Point correspondences and a similarity fit (scale, rotation, shift) from source to target.
        //    Use the features that don't change with expression (brows, eyes, nose): the lips change shape with a
        //    smile, and fitting them would squeeze a smile toward the neutral mouth it replaces.
        let tStable = Array(targetFace.innerFace.dropLast(targetFace.outerLips.count))
        let sStable = Array(sourceFace.innerFace.dropLast(sourceFace.outerLips.count))
        let (src, dst, method): ([CGPoint], [CGPoint], String) = {
            if tStable.count >= 6, tStable.count == sStable.count {
                return (sStable, tStable, "brows, eyes, nose (\(tStable.count) points)")
            }
            if targetFace.innerFace.count >= 6, targetFace.innerFace.count == sourceFace.innerFace.count {
                return (sourceFace.innerFace, targetFace.innerFace, "inner landmarks (\(targetFace.innerFace.count) points)")
            }
            return (sourceFace.anchors, targetFace.anchors, "4 anchors")
        }()
        guard src.count >= 2, src.count == dst.count, targetFace.innerFace.count >= 3 else {
            throw SwapError.missingLandmarks
        }
        let fit = similarityFit(from: src, to: dst)
        let faceH = Double(targetFace.box.height)
        let residual = rmsError(fit, src, dst) / max(faceH, 1)

        // 2. Mask: convex hull of the target's inner landmarks AND the source's (mapped into the target frame), grown
        //    about its center, feathered. Covering both keeps a wider mouth (a smile) entirely inside the mask.
        let mappedSource = sourceFace.innerFace.map { $0.applying(fit) }
        let hull = convexHull(targetFace.innerFace + mappedSource)
        let c = centroid(hull)
        let grow = CGFloat(1 + settings.maskExpand)
        var outline = hull.map { CGPoint(x: c.x + ($0.x - c.x) * grow, y: c.y + ($0.y - c.y) * grow) }
        if settings.includeChin {
            // Jawline points below the mouth, from both faces, pulled slightly inward so the edge stays on the chin
            // rather than on the neck or collar.
            let mouthY = centroid(targetFace.outerLips.isEmpty ? targetFace.innerFace : targetFace.outerLips).y
            let jaw = (targetFace.faceContour + sourceFace.faceContour.map { $0.applying(fit) }).filter { $0.y > mouthY }
            let chin = jaw.map { CGPoint(x: c.x + ($0.x - c.x) * 0.94, y: c.y + ($0.y - c.y) * 0.94) }
            if !chin.isEmpty { outline = convexHull(outline + chin) }
        }
        let W = target.image.width, H = target.image.height
        guard let hardMask = polygonMask(outline, width: W, height: H) else { throw SwapError.renderFailed }
        let extent = CGRect(x: 0, y: 0, width: W, height: H)
        let sigma = max(1, settings.feather * faceH / 2)
        let softMask = CIImage(cgImage: hardMask).clampedToExtent()
            .applyingGaussianBlur(sigma: sigma).cropped(to: extent)

        // 3. Warp the source photo into the target's frame. Our geometry is top-left origin; Core Image's is
        //    bottom-left, so conjugate the fit with a vertical flip for each image.
        let flipS = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: CGFloat(source.image.height))
        let flipT = CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: CGFloat(H))
        //    Core Image runs without color management here, so both photos must share one color space first.
        let sourceImage = ColorSpaceMatcher.converted(source.image, to: target.image.colorSpace)
        let warped = CIImage(cgImage: sourceImage)
            .transformed(by: flipS.concatenating(fit).concatenating(flipT))
            .cropped(to: extent)
        let targetCI = CIImage(cgImage: target.image)

        // 4. Color match inside the mask (mean and spread per channel), measured around the face only.
        let focus = targetFace.box.insetBy(dx: -targetFace.box.width * 0.6, dy: -targetFace.box.height * 0.6)
            .intersection(CGRect(x: 0, y: 0, width: W, height: H)).integral
        let ciFocus = CGRect(x: focus.minX, y: CGFloat(H) - focus.maxY, width: focus.width, height: focus.height)
        let ctx = CIContext(options: [.workingColorSpace: NSNull(), .outputColorSpace: NSNull()])
        var gain = [1.0, 1.0, 1.0], bias = [0.0, 0.0, 0.0]
        var placed = warped
        let maskPix = renderGray(CIImage(cgImage: hardMask), ctx, ciFocus)
        if settings.colorMatch,
           let t = renderRGBA(targetCI, ctx, ciFocus), let s = renderRGBA(warped, ctx, ciFocus), let m = maskPix {
            let ts = channelStats(t, mask: m), ss = channelStats(s, mask: m)
            for ch in 0..<3 {
                let g = ss.std[ch] > 1e-3 ? min(max(ts.std[ch] / ss.std[ch], 0.6), 1.6) : 1
                gain[ch] = g
                bias[ch] = ts.mean[ch] - g * ss.mean[ch]
            }
            let f = CIFilter(name: "CIColorMatrix")!
            f.setValue(warped, forKey: kCIInputImageKey)
            f.setValue(CIVector(x: gain[0], y: 0, z: 0, w: 0), forKey: "inputRVector")
            f.setValue(CIVector(x: 0, y: gain[1], z: 0, w: 0), forKey: "inputGVector")
            f.setValue(CIVector(x: 0, y: 0, z: gain[2], w: 0), forKey: "inputBVector")
            f.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
            f.setValue(CIVector(x: bias[0], y: bias[1], z: bias[2], w: 0), forKey: "inputBiasVector")
            placed = f.outputImage?.cropped(to: extent) ?? warped
        }

        // 5. Blend and render.
        let blended = placed.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: targetCI, kCIInputMaskImageKey: softMask,
        ]).cropped(to: extent)
        guard let rendered = ctx.createCGImage(blended, from: extent) else { throw SwapError.renderFailed }
        // The render has the target's pixel values but no profile: put the profile back (iPhone photos are Display P3).
        let out = ColorSpaceMatcher.tagged(rendered, as: target.image.colorSpace)

        // 6. Seam score: color difference between placed face and original where the edge blends (mask 0.15-0.85).
        var edge = 0.0
        if let t = renderRGBA(targetCI, ctx, ciFocus), let p = renderRGBA(placed, ctx, ciFocus),
           let sm = renderGray(softMask, ctx, ciFocus) {
            edge = edgeDifference(t, p, sm)
        }

        func delta(_ a: Double?, _ b: Double?) -> Double? { a.flatMap { x in b.map { abs(x - $0) } } }
        return SwapResult(targetPhotoID: target.id, targetFaceID: targetFace.id, sourceFaceID: sourceFace.id,
                          settings: settings, image: out, focusRect: focus, maskOutline: outline,
                          alignmentError: residual, alignmentMethod: method,
                          yawDelta: delta(targetFace.yawDeg, sourceFace.yawDeg),
                          pitchDelta: delta(targetFace.pitchDeg, sourceFace.pitchDeg),
                          rollDelta: delta(targetFace.rollDeg, sourceFace.rollDeg),
                          edgeMismatch: edge, colorGain: gain, colorBias: bias.map { $0 * 255 })
    }

    // MARK: - Geometry

    /// Least-squares similarity transform (uniform scale, rotation, translation) mapping `src` onto `dst`,
    /// in top-left-origin coordinates.
    public static func similarityFit(from src: [CGPoint], to dst: [CGPoint]) -> CGAffineTransform {
        let ms = centroid(src), md = centroid(dst)
        var num_a: CGFloat = 0, num_b: CGFloat = 0, den: CGFloat = 0
        for (s, d) in zip(src, dst) {
            let xs = s.x - ms.x, ys = s.y - ms.y, xd = d.x - md.x, yd = d.y - md.y
            num_a += xs * xd + ys * yd
            num_b += xs * yd - ys * xd
            den += xs * xs + ys * ys
        }
        guard den > 0 else { return CGAffineTransform(translationX: md.x - ms.x, y: md.y - ms.y) }
        let a = num_a / den, b = num_b / den
        // x' = a·x − b·y + tx,  y' = b·x + a·y + ty
        let tx = md.x - (a * ms.x - b * ms.y), ty = md.y - (b * ms.x + a * ms.y)
        return CGAffineTransform(a: a, b: b, c: -b, d: a, tx: tx, ty: ty)
    }

    static func rmsError(_ t: CGAffineTransform, _ src: [CGPoint], _ dst: [CGPoint]) -> Double {
        let se = zip(src, dst).map { s, d -> CGFloat in
            let p = s.applying(t)
            return (p.x - d.x) * (p.x - d.x) + (p.y - d.y) * (p.y - d.y)
        }.reduce(0, +)
        return Double(sqrt(se / CGFloat(max(src.count, 1))))
    }

    static func centroid(_ p: [CGPoint]) -> CGPoint {
        guard !p.isEmpty else { return .zero }
        return CGPoint(x: p.map(\.x).reduce(0, +) / CGFloat(p.count), y: p.map(\.y).reduce(0, +) / CGFloat(p.count))
    }

    /// Convex hull (Andrew's monotone chain), counter-clockwise.
    public static func convexHull(_ pts: [CGPoint]) -> [CGPoint] {
        let p = pts.sorted { ($0.x, $0.y) < ($1.x, $1.y) }
        guard p.count > 2 else { return p }
        func cross(_ o: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat { (a.x - o.x) * (b.y - o.y) - (a.y - o.y) * (b.x - o.x) }
        var lower: [CGPoint] = [], upper: [CGPoint] = []
        for q in p { while lower.count >= 2, cross(lower[lower.count - 2], lower.last!, q) <= 0 { lower.removeLast() }; lower.append(q) }
        for q in p.reversed() { while upper.count >= 2, cross(upper[upper.count - 2], upper.last!, q) <= 0 { upper.removeLast() }; upper.append(q) }
        return Array(lower.dropLast() + upper.dropLast())
    }

    /// A white-on-black mask of a polygon given in top-left-origin pixels.
    static func polygonMask(_ poly: [CGPoint], width: Int, height: Int) -> CGImage? {
        guard poly.count > 2, let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                                 bytesPerRow: 0, space: CGColorSpaceCreateDeviceGray(),
                                                 bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return nil }
        ctx.setFillColor(gray: 0, alpha: 1)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        ctx.translateBy(x: 0, y: CGFloat(height))
        ctx.scaleBy(x: 1, y: -1)
        ctx.setFillColor(gray: 1, alpha: 1)
        ctx.addLines(between: poly)
        ctx.closePath()
        ctx.fillPath()
        return ctx.makeImage()
    }

    // MARK: - Pixel statistics (on a crop around the face)

    struct RGBA { let w: Int, h: Int; let px: [UInt8] }

    static func renderRGBA(_ img: CIImage, _ ctx: CIContext, _ r: CGRect) -> RGBA? {
        let w = Int(r.width), h = Int(r.height)
        guard w > 0, h > 0 else { return nil }
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        ctx.render(img, toBitmap: &buf, rowBytes: w * 4, bounds: r, format: .RGBA8, colorSpace: nil)
        return RGBA(w: w, h: h, px: buf)
    }

    static func renderGray(_ img: CIImage, _ ctx: CIContext, _ r: CGRect) -> [Double]? {
        guard let rgba = renderRGBA(img, ctx, r) else { return nil }
        return stride(from: 0, to: rgba.px.count, by: 4).map { Double(rgba.px[$0 + 1]) / 255 }
    }

    /// Mean and standard deviation per channel (0...1) over pixels where the mask is mostly on.
    static func channelStats(_ img: RGBA, mask: [Double]) -> (mean: [Double], std: [Double]) {
        var sum = [0.0, 0.0, 0.0], sq = [0.0, 0.0, 0.0], n = 0.0
        for i in 0..<(img.w * img.h) where mask[i] > 0.5 && img.px[i * 4 + 3] > 0 {
            for ch in 0..<3 {
                let v = Double(img.px[i * 4 + ch]) / 255
                sum[ch] += v; sq[ch] += v * v
            }
            n += 1
        }
        guard n > 0 else { return ([0, 0, 0], [0, 0, 0]) }
        let mean = sum.map { $0 / n }
        let std = (0..<3).map { sqrt(max(sq[$0] / n - mean[$0] * mean[$0], 0)) }
        return (mean, std)
    }

    /// Mean absolute color difference (0-255) between two images over the feathered edge band of a soft mask.
    static func edgeDifference(_ a: RGBA, _ b: RGBA, _ soft: [Double]) -> Double {
        var total = 0.0, n = 0.0
        for i in 0..<(a.w * a.h) where soft[i] > 0.15 && soft[i] < 0.85 && b.px[i * 4 + 3] > 0 {
            var d = 0.0
            for ch in 0..<3 { d += abs(Double(a.px[i * 4 + ch]) - Double(b.px[i * 4 + ch])) }
            total += d / 3; n += 1
        }
        return n > 0 ? total / n : 0
    }
}
