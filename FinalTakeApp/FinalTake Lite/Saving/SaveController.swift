import FinalTakeCore
import Observation
import UIKit

/// Saves the Final Take to Photos and tells the screens what to show: disabled buttons, an alert or the
/// "Saved to Photos" message.
@Observable
final class SaveController {
  /// How long "Saved to Photos" stays on screen.
  static var savedMessageDuration: Duration {
    #if DEBUG
    // UI tests look for the message about once a second, so a 2 second message can pass between two looks.
    // `-savedMessageSeconds 6` keeps it on screen longer. Release builds ignore the argument.
    let arguments = ProcessInfo.processInfo.arguments
    if let index = arguments.firstIndex(of: "-savedMessageSeconds"), index + 1 < arguments.count,
       let seconds = Double(arguments[index + 1]), seconds > 0 {
      return .seconds(seconds)
    }
    #endif
    return .seconds(2)
  }

  /// True while saving: both buttons on Final Take are disabled.
  private(set) var isSaving = false
  /// The text of the alert to show, if any. Saving failed, so the user stays on Final Take.
  private(set) var alertMessage: String?
  /// True while "Saved to Photos" is on screen.
  private(set) var showsSavedMessage = false

  /// Saves the result as a new photo with the base photo's date and location. Returns true when it worked.
  func save(
    _ output: FinalTakeOutput,
    basePhoto: SelectedPhoto?,
    library: any PhotoLibraryProviding,
    saver: any PhotoSaving
  ) async -> Bool {
    guard !isSaving else { return false }
    isSaving = true
    defer { isSaving = false }
    var metadata = PhotoMetadata()
    if let basePhoto { metadata = await BasePhotoMetadata.load(for: basePhoto, library: library) }
    guard let encoded = await SavedImageEncoder.encodeInBackground(output.image, metadata: metadata) else {
      alertMessage = PhotoSaveError.encodingFailed.message
      return false
    }
    do {
      try await saver.save(encoded)
      return true
    } catch let error as PhotoSaveError {
      alertMessage = error.message
    } catch {
      alertMessage = PhotoSaveError.failed.message
    }
    return false
  }

  /// OK on an alert.
  func dismissAlert() {
    alertMessage = nil
  }

  /// Shows "Saved to Photos" for a moment, and announces it to VoiceOver.
  func showSavedMessage() async {
    showsSavedMessage = true
    AccessibilityNotification.Announcement(String(localized: "Saved to Photos")).post()
    try? await Task.sleep(for: Self.savedMessageDuration)
    showsSavedMessage = false
  }
}
