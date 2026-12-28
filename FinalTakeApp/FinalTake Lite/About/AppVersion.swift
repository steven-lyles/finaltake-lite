import Foundation

/// The version and build number shown on the About sheet, read from the app's Info.plist.
enum AppVersion {
  /// `CFBundleShortVersionString`, for example "1.0.1".
  static var shortVersion: String { value(for: "CFBundleShortVersionString") }
  /// `CFBundleVersion`, for example "098231".
  static var buildNumber: String { value(for: "CFBundleVersion") }

  private static func value(for key: String) -> String {
    Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "?"
  }
}
