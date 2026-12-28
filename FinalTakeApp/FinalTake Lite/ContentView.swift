import SwiftUI

/// The app's root view. Milestone 1 shows only Home; the flow to Final Take comes in Milestone 3.
struct ContentView: View {
  var body: some View {
    HomeView(viewModel: HomeViewModel(photos: Self.launchPhotos))
  }

  /// Photos to start with. Always empty in release builds; debug builds can be launched with
  /// `-seedSamplePhotos` so UI tests have photos to work with before Milestone 2 loads real ones.
  private static var launchPhotos: [SelectedPhoto] {
    #if DEBUG
    SampleData.isRequestedAtLaunch ? SampleData.photos : []
    #else
    []
    #endif
  }
}

#Preview {
  ContentView()
}
