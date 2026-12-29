import Foundation
import ImageIO

/// Where a photo was taken.
nonisolated struct PhotoLocation: Equatable, Sendable {
  let latitude: Double
  let longitude: Double
  /// Meters above sea level, if the photo recorded it.
  let altitude: Double?
}

/// The metadata the app copies from the base photo onto the Final Take (spec, Saved output).
nonisolated struct PhotoMetadata: Equatable, Sendable {
  var captureDate: Date?
  /// Nil when the photo has none, or when the picker removed it.
  var location: PhotoLocation?
}

/// Reads and writes the date and GPS fields of an image file's metadata.
nonisolated enum PhotoMetadataReader {
  /// The date and location stored in an image file's metadata.
  static func read(from data: Data) -> PhotoMetadata {
    guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return PhotoMetadata() }
    let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
    return PhotoMetadata(captureDate: captureDate(in: properties), location: location(in: properties))
  }

  /// The EXIF "date taken", read as local time because EXIF stores no time zone.
  static func captureDate(in properties: [CFString: Any]?) -> Date? {
    let exif = properties?[kCGImagePropertyExifDictionary] as? [CFString: Any]
    guard let text = exif?[kCGImagePropertyExifDateTimeOriginal] as? String else { return nil }
    return exifDateFormatter().date(from: text)
  }

  /// EXIF text for a date, in local time.
  static func exifText(for date: Date) -> String {
    exifDateFormatter().string(from: date)
  }

  private static func exifDateFormatter() -> DateFormatter {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "yyyy:MM:dd HH:mm:ss"
    return formatter
  }

  private static func location(in properties: [CFString: Any]?) -> PhotoLocation? {
    guard let gps = properties?[kCGImagePropertyGPSDictionary] as? [CFString: Any],
          let latitude = gps[kCGImagePropertyGPSLatitude] as? Double,
          let longitude = gps[kCGImagePropertyGPSLongitude] as? Double else { return nil }
    let south = (gps[kCGImagePropertyGPSLatitudeRef] as? String) == "S"
    let west = (gps[kCGImagePropertyGPSLongitudeRef] as? String) == "W"
    var altitude = gps[kCGImagePropertyGPSAltitude] as? Double
    if let below = gps[kCGImagePropertyGPSAltitudeRef] as? Int, below == 1 { altitude = altitude.map { -$0 } }
    return PhotoLocation(latitude: south ? -latitude : latitude, longitude: west ? -longitude : longitude,
                         altitude: altitude)
  }
}
