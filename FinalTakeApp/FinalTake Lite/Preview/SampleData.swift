#if DEBUG
import UIKit

/// Sample photos for previews and UI tests, read from `design/sample-images/` in the repo.
///
/// The images are read from disk by path, never added to the app bundle, so they cannot
/// ship in the release app (spec, Sample images). This type exists in debug builds only.
enum SampleData {
  /// The repository root. This file is `<root>/FinalTakeApp/FinalTake Lite/Preview/SampleData.swift`.
  private static let repositoryRoot: URL = {
    var url = URL(fileURLWithPath: #filePath)
    for _ in 0..<4 { url.deleteLastPathComponent() }
    return url
  }()

  private static func image(at relativePath: String) -> UIImage {
    let path = repositoryRoot.appending(path: relativePath).path
    return UIImage(contentsOfFile: path) ?? UIImage()
  }

  /// When the first sample photo was "taken". The others follow 20 seconds apart, as in the real set.
  private static let firstPhotoDate = Date(timeIntervalSinceReferenceDate: 800_000_000)

  /// The six group photos in shooting order, `group-01` to `group-06`.
  static var photos: [SelectedPhoto] { photos(count: 6) }

  /// `count` photos (up to 10), reusing the six samples with unique identifiers when more are needed.
  static func photos(count: Int) -> [SelectedPhoto] {
    (0..<count).map { index in
      let number = index % 6 + 1
      return SelectedPhoto(
        id: "group-0\(number)-\(index)",
        thumbnail: image(at: "design/sample-images/group/group-0\(number).jpeg"),
        captureDate: firstPhotoDate.addingTimeInterval(Double(index) * 20)
      )
    }
  }

  /// A stand-in for engine output, used only by previews of the Final Take screen.
  static var finalTakeImage: UIImage { image(at: "design/sample-images/final-take.jpeg") }

  /// True when the app was launched with `-seedSamplePhotos`, which UI tests use to start with photos.
  static var isRequestedAtLaunch: Bool {
    ProcessInfo.processInfo.arguments.contains("-seedSamplePhotos")
  }
}
#endif
