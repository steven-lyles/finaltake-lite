import Photos
import PhotosUI
import UIKit

/// Opens iOS's screen for choosing which photos the app may see (limited access).
enum LimitedLibraryPicker {
  /// Presents the picker, then calls `onFinish` once the user is done.
  @MainActor
  static func present(onFinish: @escaping @MainActor () -> Void) {
    guard let presenter = topViewController() else { return }
    PHPhotoLibrary.shared().presentLimitedLibraryPicker(from: presenter) { _ in
      Task { @MainActor in onFinish() }
    }
  }

  @MainActor
  private static func topViewController() -> UIViewController? {
    let scene = UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive }
    var controller = (scene as? UIWindowScene)?.keyWindow?.rootViewController
    while let presented = controller?.presentedViewController { controller = presented }
    return controller
  }
}
