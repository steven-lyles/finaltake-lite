import SwiftUI

/// The app's root view. Milestone 2 shows only Home; the flow to Final Take comes in Milestone 3.
struct ContentView: View {
  var body: some View {
    HomeView(viewModel: HomeViewModel(library: Self.photoLibrary))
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
