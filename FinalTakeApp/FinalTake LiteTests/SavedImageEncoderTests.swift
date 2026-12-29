import CoreGraphics
import Foundation
import ImageIO
import Testing
@testable import FinalTake_Lite

/// The saved file carries the base photo's date, location and color profile (spec, Saved output and Testing).
struct SavedImageEncoderTests {
  private let date = Date(timeIntervalSinceReferenceDate: 800_000_000)
  private let location = PhotoLocation(latitude: 48.8584, longitude: -122.2945, altitude: 35)

  /// A plain 128 x 128 image in the given color space.
  private func makeImage(colorSpaceName: CFString = CGColorSpace.displayP3) -> CGImage {
    let context = CGContext(data: nil, width: 128, height: 128, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: colorSpaceName)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.setFillColor(red: 0.8, green: 0.4, blue: 0.2, alpha: 1)
    context.fill(CGRect(x: 0, y: 0, width: 128, height: 128))
    return context.makeImage()!
  }

  private func properties(of encoded: EncodedPhoto) -> [CFString: Any] {
    let source = CGImageSourceCreateWithData(encoded.data as CFData, nil)!
    return CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
  }

  @Test func theFileKeepsTheBasePhotosDate() throws {
    let encoded = try #require(SavedImageEncoder.encode(makeImage(), metadata: PhotoMetadata(captureDate: date)))
    #expect(PhotoMetadataReader.read(from: encoded.data).captureDate == date)
  }

  @Test func theFileKeepsTheBasePhotosLocation() throws {
    let metadata = PhotoMetadata(captureDate: date, location: location)
    let encoded = try #require(SavedImageEncoder.encode(makeImage(), metadata: metadata))
    let read = try #require(PhotoMetadataReader.read(from: encoded.data).location)
    #expect(abs(read.latitude - 48.8584) < 0.0001)
    #expect(abs(read.longitude - -122.2945) < 0.0001)
    #expect(read.altitude == 35)
  }

  @Test func aPhotoWithoutALocationIsSavedWithoutOne() throws {
    let encoded = try #require(SavedImageEncoder.encode(makeImage(), metadata: PhotoMetadata(captureDate: date)))
    #expect(PhotoMetadataReader.read(from: encoded.data).location == nil)
    #expect(properties(of: encoded)[kCGImagePropertyGPSDictionary] == nil)
  }

  @Test func theFileKeepsTheColorProfile() throws {
    let encoded = try #require(SavedImageEncoder.encode(makeImage(), metadata: PhotoMetadata()))
    #expect(properties(of: encoded)[kCGImagePropertyProfileName] as? String == "Display P3")
  }

  @Test func sRGBStaysSRGB() throws {
    let encoded = try #require(SavedImageEncoder.encode(makeImage(colorSpaceName: CGColorSpace.sRGB),
                                                        metadata: PhotoMetadata()))
    #expect(properties(of: encoded)[kCGImagePropertyProfileName] as? String == "sRGB IEC61966-2.1")
  }

  @Test func orientationIsNormalBecauseTheImageIsAlreadyUpright() throws {
    let encoded = try #require(SavedImageEncoder.encode(makeImage(), metadata: PhotoMetadata(captureDate: date)))
    #expect(properties(of: encoded)[kCGImagePropertyOrientation] as? Int == 1)
  }

  @Test func heicIsPreferred() throws {
    let encoded = try #require(SavedImageEncoder.encode(makeImage(), metadata: PhotoMetadata()))
    #expect(encoded.typeIdentifier == "public.heic")
  }
}
