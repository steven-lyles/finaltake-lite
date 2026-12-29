import PhotosUI
import SwiftUI

/// The Home screen: the selected photos, About, Reset, Generate and Choose photos.
struct HomeView: View {
  @State private var viewModel: HomeViewModel
  @State private var showsAbout = false
  @State private var showsPicker = false
  @State private var pickerSelection: [PhotosPickerItem] = []
  @Environment(\.scenePhase) private var scenePhase
  @Environment(\.openURL) private var openURL

  init(viewModel: HomeViewModel = HomeViewModel()) {
    _viewModel = State(initialValue: viewModel)
  }

  var body: some View {
    VStack(spacing: 0) {
      HomeTopRow(canReset: viewModel.canReset, onAbout: { showsAbout = true }, onReset: viewModel.reset)
      if viewModel.showsLimitedNotice {
        LimitedAccessNotice(onChooseMore: chooseMoreVisiblePhotos, onDismiss: viewModel.dismissLimitedNotice)
      }
      photoArea
      hints
      HomeBottomRow(
        canGenerate: viewModel.canStartGenerating,
        canChoosePhotos: viewModel.canAddPhotos,
        onGenerate: viewModel.generate,
        onChoosePhotos: { showsPicker = true }
      )
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Layout.screenBackground.ignoresSafeArea())
    .sheet(isPresented: $showsAbout) {
      AboutView { showsAbout = false }
    }
    .photosPicker(
      isPresented: $showsPicker,
      selection: $pickerSelection,
      maxSelectionCount: max(viewModel.freePlaces, 1),
      selectionBehavior: .ordered,
      matching: .images,
      photoLibrary: .shared()
    )
    .onChange(of: pickerSelection) { _, items in addPicked(items) }
    .task { await viewModel.start() }
    .onChange(of: scenePhase) { _, phase in
      if phase == .active { Task { await viewModel.refreshFromLibrary() } }
    }
  }

  private var photoArea: some View {
    GeometryReader { proxy in
      ScrollView {
        Group {
          if viewModel.photos.isEmpty {
            EmptyPhotosView(containerWidth: proxy.size.width)
          } else {
            PhotoGridView(
              photos: viewModel.photos,
              containerWidth: proxy.size.width,
              bestPhotoID: viewModel.generation.bestPhotoID
            ) {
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

  /// The text under the photos: how many more are needed, the limit, or the access message.
  @ViewBuilder
  private var hints: some View {
    if viewModel.needsMorePhotos {
      Text("Add at least 2 photos")
        .font(.title3)
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .padding(.horizontal, Layout.sideMargin)
        .padding(.vertical, 12)
    }
    if !viewModel.canAddPhotos {
      PhotoLimitHint()
    }
    if viewModel.showsDeniedNotice {
      PhotoAccessDeniedNotice(onOpenSettings: openSettings)
    }
  }

  /// Adds the picker's selection, then empties it so the picker opens with nothing selected next time.
  private func addPicked(_ items: [PhotosPickerItem]) {
    guard !items.isEmpty else { return }
    pickerSelection = []
    Task {
      viewModel.addPickedPhotos(await PickedPhotoLoader.load(items))
    }
  }

  private func chooseMoreVisiblePhotos() {
    LimitedLibraryPicker.present {
      Task { await viewModel.refreshFromLibrary() }
    }
  }

  private func openSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
  }
}
