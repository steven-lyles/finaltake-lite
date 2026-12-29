import FinalTakeCore
import SwiftUI

/// The app's root view: Home, with the generating overlay on top of it, or the Final Take screen instead of it.
///
/// The photos live in the view model, so Home shows the same ones when Final Take, an alert or Cancel
/// brings the user back. Home is removed while Final Take shows: hiding it with a modifier still left
/// its buttons reachable for VoiceOver and UI tests.
struct ContentView: View {
  @State private var home: HomeViewModel

  init() {
    _home = State(initialValue: HomeViewModel(library: Self.photoLibrary))
  }

  var body: some View {
    let generation = home.generation
    ZStack {
      if let take = generation.take {
        finalTake(take, onStartOver: generation.startOver)
      } else {
        HomeView(viewModel: home)
        if generation.showsOverlay {
          GeneratingOverlay(progress: generation.progress, onCancel: generation.cancel)
            .transition(.opacity)
        }
      }
    }
    .alert(
      Text(verbatim: "FinalTake Lite"),
      isPresented: Binding(get: { generation.alertMessage != nil }, set: { if !$0 { generation.dismissAlert() } }),
      actions: { Button("OK", action: generation.dismissAlert) },
      message: { Text(generation.alertMessage ?? "") }
    )
  }

  private func finalTake(_ take: FinalTakeOutput, onStartOver: @escaping () -> Void) -> some View {
    FinalTakeView(
      image: UIImage(cgImage: take.image),
      partialMessage: PartialResultMessage.text(
        improvedFaceCount: take.improvedFaceCount,
        unimprovedFaceCount: take.unimprovedFaceCount,
        missingPersonCount: take.missingPersonCount
      ),
      isSaving: false,
      onSave: {
        // TODO: Implement (Milestone 4: save to Photos)
      },
      onStartOver: onStartOver
    )
  }

  /// The real photo library. Debug builds can swap in a scripted one with launch arguments,
  /// so UI tests don't depend on what is in the Simulator's library (see `LaunchPhotoLibrary`).
  private static var photoLibrary: any PhotoLibraryProviding {
    #if DEBUG
    LaunchPhotoLibrary.library
    #else
    SystemPhotoLibrary()
    #endif
  }
}

#Preview {
  ContentView()
}
