import Foundation
import CoreGraphics
import ImageIO

/// One photo of the session, decoded upright (EXIF orientation applied) and downscaled for analysis.
public struct SessionPhoto: Identifiable, @unchecked Sendable {
    public let id: Int
    public let url: URL
    /// Upright analysis image. All geometry in FinalTakeCore uses this image's pixels, top-left origin.
    public let image: CGImage
    /// Pixel size of the original file, as stored (before orientation).
    public let originalPixelSize: CGSize
    public let captureDate: Date?

    public var fileName: String { url.lastPathComponent }
    public var size: CGSize { CGSize(width: image.width, height: image.height) }

    /// A photo that is already decoded and upright, for apps that don't load from a folder.
    /// `name` is only a label (for example the photo library identifier).
    public init(id: Int, name: String, image: CGImage, captureDate: Date?) {
        self.init(id: id, url: URL(fileURLWithPath: name), image: image,
                  originalPixelSize: CGSize(width: image.width, height: image.height), captureDate: captureDate)
    }

    init(id: Int, url: URL, image: CGImage, originalPixelSize: CGSize, captureDate: Date?) {
        self.id = id; self.url = url; self.image = image
        self.originalPixelSize = originalPixelSize; self.captureDate = captureDate
    }

    /// The same photo with different pixels (used while edits accumulate on the base photo).
    func with(image newImage: CGImage) -> SessionPhoto {
        SessionPhoto(id: id, url: url, image: newImage, originalPixelSize: originalPixelSize, captureDate: captureDate)
    }
}

public enum SessionError: Error, LocalizedError {
    case notAFolder(URL)
    case noImages(URL)

    public var errorDescription: String? {
        switch self {
        case .notAFolder(let u): return "\(u.path) is not a folder."
        case .noImages(let u): return "No photos found in \(u.lastPathComponent). Supported: jpg, heic, png, tiff."
        }
    }
}

public enum SessionLoader {
    public static let imageExtensions: Set<String> = ["jpg", "jpeg", "heic", "heif", "png", "tif", "tiff"]

    /// Dataset folders (dataset1, dataset2, ...) inside a root folder, in natural order.
    public static func datasets(in root: URL) -> [URL] {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: [.isDirectoryKey],
                                                      options: [.skipsHiddenFiles]) else { return [] }
        return items
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    /// Loads every photo in a dataset folder. Sorted by capture time when every photo has one, else by name.
    /// `maxDimension` limits the longest side in pixels; 0 (the default) keeps full resolution.
    public static func load(dataset: URL, maxDimension: Int = 0) throws -> [SessionPhoto] {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: dataset.path, isDirectory: &isDir), isDir.boolValue else {
            throw SessionError.notAFolder(dataset)
        }
        let files = try FileManager.default
            .contentsOfDirectory(at: dataset, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])
            .filter { imageExtensions.contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }

        var loaded: [(URL, CGImage, CGSize, Date?)] = []
        for url in files {
            guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let photo = decode(src, maxDimension: maxDimension) else { continue }
            loaded.append((url, photo.image, photo.pixelSize, photo.captureDate))
        }
        guard !loaded.isEmpty else { throw SessionError.noImages(dataset) }
        if loaded.allSatisfy({ $0.3 != nil }) {
            loaded.sort { ($0.3!, $0.0.lastPathComponent) < ($1.3!, $1.0.lastPathComponent) }
        }
        return loaded.enumerated().map { i, t in
            SessionPhoto(id: i, url: t.0, image: t.1, originalPixelSize: t.2, captureDate: t.3)
        }
    }

    /// Decodes an image upright, at most `maxDimension` pixels on its longest side (0 = full resolution).
    static func decode(_ src: CGImageSource,
                       maxDimension: Int) -> (image: CGImage, pixelSize: CGSize, captureDate: Date?)? {
        let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any] ?? [:]
        let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue ?? 0
        let h = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue ?? 0
        let fullSide = Int(max(w, h))
        let side = maxDimension > 0 && fullSide > 0 ? min(maxDimension, fullSide) : max(fullSide, 1)
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,   // applies EXIF orientation
            kCGImageSourceThumbnailMaxPixelSize: side,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return (img, CGSize(width: w, height: h), captureDate(props))
    }

    private static func captureDate(_ props: [CFString: Any]) -> Date? {
        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any]
        guard let s = exif?[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy:MM:dd HH:mm:ss"
        return f.date(from: s)
    }
}
