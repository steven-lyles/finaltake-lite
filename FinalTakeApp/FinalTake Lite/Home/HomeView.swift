import SwiftUI

/// The Home screen: the selected photos, About, Reset, Generate and Choose photos.
struct HomeView: View {
  @State private var viewModel: HomeViewModel
  @State private var showsAbout = false

  init(viewModel: HomeViewModel = HomeViewModel()) {
    _viewModel = State(initialValue: viewModel)
  }

  var body: some View {
    VStack(spacing: 0) {
      HomeTopRow(canReset: viewModel.canReset, onAbout: { showsAbout = true }, onReset: viewModel.reset)
      photoArea
      if viewModel.needsMorePhotos {
        Text("Add at least 2 photos")
          .font(.title3)
          .foregroundStyle(.white)
          .multilineTextAlignment(.center)
          .padding(.horizontal, Layout.sideMargin)
          .padding(.vertical, 12)
      }
      HomeBottomRow(
        canGenerate: viewModel.canGenerate,
        canChoosePhotos: viewModel.canAddPhotos,
        onGenerate: viewModel.generate,
        onChoosePhotos: viewModel.choosePhotos
      )
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Layout.screenBackground.ignoresSafeArea())
    .sheet(isPresented: $showsAbout) {
      AboutView { showsAbout = false }
    }
  }

  private var photoArea: some View {
    GeometryReader { proxy in
      ScrollView {
        Group {
          if viewModel.photos.isEmpty {
            EmptyPhotosView(containerWidth: proxy.size.width)
          } else {
            PhotoGridView(photos: viewModel.photos, containerWidth: proxy.size.width) {
              viewModel.remove($0)
            }
          }
        }
        .padding(.top, Layout.gridTopPadding)
        .padding(.bottom, Layout.gridTopPadding / 2)
      }
      .scrollBounceBehavior(.basedOnSize)
    }
  }
}
