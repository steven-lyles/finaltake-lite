import Foundation
import CoreGraphics
import ImageIO
import CoreText
import UniformTypeIdentifiers

/// A machine-readable record of one run: inputs, settings, and every face's measurements and verdict.
public struct SessionReport: Codable, Sendable {
    public struct PhotoEntry: Codable, Sendable {
        public let id: Int
        public let file: String
        public let analysisSize: CGSize
        public let captureDate: Date?
        public let faces: [FaceEntry]
    }
    public struct FaceEntry: Codable, Sendable {
        public let face: DetectedFace
        public let score: FaceScore?
    }

    public let dataset: String
    public let createdAt: Date
    public let lastStep: String
    public let thresholds: Thresholds
    public let photos: [PhotoEntry]

    public init(dataset: String, lastStep: PipelineStep, thresholds: Thresholds,
                photos: [SessionPhoto], faces: [DetectedFace], scores: [Int: FaceScore]) {
        self.dataset = dataset
        self.createdAt = Date()
        self.lastStep = lastStep.title
        self.thresholds = thresholds
        self.photos = photos.map { p in
            PhotoEntry(id: p.id, file: p.fileName, analysisSize: p.size, captureDate: p.captureDate,
                       faces: faces.filter { $0.photoID == p.id }.map { FaceEntry(face: $0, score: scores[$0.id]) })
        }
    }

    public func write(to url: URL) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        enc.dateEncodingStrategy = .iso8601
        try enc.encode(self).write(to: url, options: .atomic)
    }
}

/// Draws face boxes, eye outlines and labels onto a photo, for exported images.
public enum Annotator {
    public static func statusColor(_ s: FaceScore.Status?) -> CGColor {
        switch s {
        case .good?: return CGColor(red: 0.15, green: 0.75, blue: 0.35, alpha: 1)
        case .fair?: return CGColor(red: 0.95, green: 0.65, blue: 0.1, alpha: 1)
        case .poor?: return CGColor(red: 0.9, green: 0.2, blue: 0.2, alpha: 1)
        case .background?: return CGColor(gray: 0.6, alpha: 1)
        case nil: return CGColor(red: 0.2, green: 0.55, blue: 0.95, alpha: 1)   // detected, not yet scored
        }
    }

    public static func annotate(_ photo: SessionPhoto, faces: [DetectedFace], scores: [Int: FaceScore]) -> CGImage? {
        let w = photo.image.width, h = photo.image.height
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.draw(photo.image, in: CGRect(x: 0, y: 0, width: w, height: h))
        // Our geometry is top-left origin; flip so we can draw in it directly.
        ctx.translateBy(x: 0, y: CGFloat(h))
        ctx.scaleBy(x: 1, y: -1)
        let lineWidth = max(2, CGFloat(max(w, h)) / 500)
        for f in faces where f.photoID == photo.id {
            let s = scores[f.id]
            let color = statusColor(s?.status)
            ctx.setStrokeColor(color)
            ctx.setLineWidth(lineWidth)
            ctx.stroke(f.box)
            for eye in [f.leftEye, f.rightEye] where eye.count > 2 {
                ctx.addLines(between: eye + [eye[0]])
                ctx.strokePath()
            }
            let label = s.map { String(format: "#%d  %.2f", f.id, $0.score) } ?? "#\(f.id)"
            drawLabel(label, at: CGPoint(x: f.box.minX, y: f.box.minY - lineWidth), color: color, in: ctx,
                      fontSize: max(14, f.box.height / 7))
        }
        return ctx.makeImage()
    }

    static func drawLabel(_ text: String, at p: CGPoint, color: CGColor, in ctx: CGContext, fontSize: CGFloat) {
        let font = CTFontCreateWithName("Helvetica-Bold" as CFString, fontSize, nil)
        let attrs: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): font,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
        ctx.saveGState()
        // Text draws upright in an un-flipped frame: flip locally around the baseline.
        ctx.textMatrix = .identity
        ctx.translateBy(x: p.x, y: p.y)
        ctx.scaleBy(x: 1, y: -1)
        ctx.textPosition = .zero
        CTLineDraw(line, ctx)
        ctx.restoreGState()
    }

    public static func writePNG(_ image: CGImage, to url: URL) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw CocoaError(.fileWriteUnknown)
        }
        CGImageDestinationAddImage(dest, image, nil)
        if !CGImageDestinationFinalize(dest) { throw CocoaError(.fileWriteUnknown) }
    }
}

/// Writes a run's report and annotated images into `outputRoot/<dataset>/`.
public enum Exporter {
    @discardableResult
    public static func export(dataset: String, outputRoot: URL, lastStep: PipelineStep, thresholds: Thresholds,
                              photos: [SessionPhoto], faces: [DetectedFace], scores: [Int: FaceScore]) throws -> URL {
        let dir = outputRoot.appendingPathComponent(dataset, isDirectory: true)
        let annotated = dir.appendingPathComponent("annotated", isDirectory: true)
        try FileManager.default.createDirectory(at: annotated, withIntermediateDirectories: true)
        try SessionReport(dataset: dataset, lastStep: lastStep, thresholds: thresholds,
                          photos: photos, faces: faces, scores: scores)
            .write(to: dir.appendingPathComponent("report.json"))
        for p in photos {
            if let img = Annotator.annotate(p, faces: faces, scores: scores) {
                let name = (p.fileName as NSString).deletingPathExtension + ".png"
                try Annotator.writePNG(img, to: annotated.appendingPathComponent(name))
            }
        }
        return dir
    }
}
