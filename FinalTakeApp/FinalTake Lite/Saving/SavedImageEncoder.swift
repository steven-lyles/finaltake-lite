import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// A Final Take turned into a file, ready for the photo library.
nonisolated struct EncodedPhoto: Sendable {
  let data: Data
  /// `public.heic`, or `public.jpeg` if HEIC encoding failed.
  let typeIdentifier: String
  let metadata: PhotoMetadata
}

/// Encodes the Final Take as HEIC, or JPEG if HEIC is not available, keeping the image's color profile and
/// writing the base photo's date and location (spec, Saved output).
nonisolated enum SavedImageEncoder {
  /// Encoding quality, 0 to 1. The photo has already been through the engine, so it stays high.
  private static let quality = 0.9

  static func encode(_ image: CGImage, metadata: PhotoMetadata) -> EncodedPhoto? {
    for type in [UTType.heic, UTType.jpeg] {
      if let data = encode(image, as: type, metadata: metadata) {
        return EncodedPhoto(data: data, typeIdentifier: type.identifier, metadata: metadata)
      }
    }
    return nil
  }

  /// The same as `encode`, off the main thread: encoding a 12 MP image takes a moment.
  @concurrent
  static func encodeInBackground(_ image: CGImage, metadata: PhotoMetadata) async -> EncodedPhoto? {
    encode(image, metadata: metadata)
  }

  private static func encode(_ image: CGImage, as type: UTType, metadata: PhotoMetadata) -> Data? {
    let output = NSMutableData()
    guard let destination = CGImageDestinationCreateWithData(output, type.identifier as CFString, 1, nil) else {
      return nil
    }
    // The image is already upright, so orientation is "up". The color space travels with the CGImage.
    CGImageDestinationAddImage(destination, image, properties(for: metadata) as CFDictionary)
    return CGImageDestinationFinalize(destination) ? output as Data : nil
  }

  private static func properties(for metadata: PhotoMetadata) -> [CFString: Any] {
    var properties: [CFString: Any] = [
      kCGImagePropertyOrientation: 1,
      kCGImageDestinationLossyCompressionQuality: quality,
    ]
    if let date = metadata.captureDate {
      let text = PhotoMetadataReader.exifText(for: date)
      properties[kCGImagePropertyExifDictionary] = [
        kCGImagePropertyExifDateTimeOriginal: text,
        kCGImagePropertyExifDateTimeDigitized: text,
      ]
      properties[kCGImagePropertyTIFFDictionary] = [kCGImagePropertyTIFFDateTime: text]
    }
    if let location = metadata.location {
      properties[kCGImagePropertyGPSDictionary] = gps(for: location)
    }
    return properties
  }

  private static func gps(for location: PhotoLocation) -> [CFString: Any] {
    var gps: [CFString: Any] = [
      kCGImagePropertyGPSLatitude: abs(location.latitude),
      kCGImagePropertyGPSLatitudeRef: location.latitude < 0 ? "S" : "N",
      kCGImagePropertyGPSLongitude: abs(location.longitude),
      kCGImagePropertyGPSLongitudeRef: location.longitude < 0 ? "W" : "E",
    ]
    if let altitude = location.altitude {
      gps[kCGImagePropertyGPSAltitude] = abs(altitude)
      gps[kCGImagePropertyGPSAltitudeRef] = altitude < 0 ? 1 : 0
    }
    return gps
  }
}
