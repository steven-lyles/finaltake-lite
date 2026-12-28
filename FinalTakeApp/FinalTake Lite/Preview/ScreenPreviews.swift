#if DEBUG
import SwiftUI

// One preview per screen state, in this order (RenderPreview uses the index):
// 0 Home with 6 photos, 1 Home with no photos, 2 Home with 1 photo, 3 Home with 10 photos,
// 4 Generating overlay, 5 Final Take, 6 Final Take with a partial result, 7 About.

#Preview("Home, 6 photos") {
  HomeView(viewModel: HomeViewModel(photos: SampleData.photos))
}

#Preview("Home, no photos") {
  HomeView()
}

#Preview("Home, 1 photo") {
  HomeView(viewModel: HomeViewModel(photos: SampleData.photos(count: 1)))
}

#Preview("Home, 10 photos") {
  HomeView(viewModel: HomeViewModel(photos: SampleData.photos(count: 10)))
}

#Preview("Generating overlay") {
  ZStack {
    HomeView(viewModel: HomeViewModel(photos: SampleData.photos))
    GeneratingOverlay(progress: 0.45) {}
  }
}

#Preview("Final Take") {
  FinalTakeView(image: SampleData.finalTakeImage, partialMessage: nil, isSaving: false, onSave: {}, onStartOver: {})
}

#Preview("Final Take, partial result") {
  FinalTakeView(
    image: SampleData.finalTakeImage,
    partialMessage: PartialResultMessage.text(improvedFaceCount: 2, unimprovedFaceCount: 1, missingPersonCount: 0),
    isSaving: false,
    onSave: {},
    onStartOver: {}
  )
}

#Preview("About") {
  AboutView {}
}
#endif
