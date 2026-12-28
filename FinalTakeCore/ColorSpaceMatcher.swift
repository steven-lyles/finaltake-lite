import CoreGraphics
import Foundation

/// Keeps a photo's color profile intact through a swap, which renders without color management.
enum ColorSpaceMatcher {
  /// The image redrawn in `target`, or the image itself when it already uses that space or can't be converted.
  static func converted(_ image: CGImage, to target: CGColorSpace?) -> CGImage {
    guard let target, target.model == .rgb, let source = image.colorSpace, !isSame(source, target),
          let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                  bytesPerRow: 0, space: target,
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return image }
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    return context.makeImage() ?? image
  }

  /// The same pixel values labeled with `space`. No conversion happens.
  static func tagged(_ image: CGImage, as space: CGColorSpace?) -> CGImage {
    guard let space, space.model == .rgb else { return image }
    return image.copy(colorSpace: space) ?? image
  }

  private static func isSame(_ first: CGColorSpace, _ second: CGColorSpace) -> Bool {
    if let firstName = first.name, let secondName = second.name { return firstName == secondName }
    return CFEqual(first, second)
  }
}
