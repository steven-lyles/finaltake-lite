import SwiftUI

/// About (left), the title and Reset (right).
struct HomeTopRow: View {
  let canReset: Bool
  let onAbout: () -> Void
  let onReset: () -> Void

  var body: some View {
    ZStack {
      Text("Selected Photos")
        .font(.title3)
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        // Keeps a long title (large text sizes) clear of both buttons.
        .padding(.horizontal, Layout.circleButtonDiameter + Layout.topRowHorizontalPadding)
      HStack {
        CircleIconButton(systemImage: "info", accessibilityLabel: "About", action: onAbout)
        Spacer()
        CornerIconButton(systemImage: "arrow.clockwise", accessibilityLabel: "Clear photos", action: onReset)
          .disabled(!canReset)
      }
    }
    .padding(.horizontal, Layout.topRowHorizontalPadding)
    .padding(.top, Layout.topRowTopPadding)
  }
}

/// Generate (left) and Choose photos (right).
struct HomeBottomRow: View {
  let canGenerate: Bool
  let canChoosePhotos: Bool
  let onGenerate: () -> Void
  let onChoosePhotos: () -> Void

  var body: some View {
    HStack {
      CornerIconButton(systemImage: "wand.and.sparkles", accessibilityLabel: "Generate Final Take", action: onGenerate)
        .disabled(!canGenerate)
      Spacer()
      CornerIconButton(systemImage: "photo.stack", accessibilityLabel: "Choose photos", action: onChoosePhotos)
        .disabled(!canChoosePhotos)
    }
    .padding(.horizontal, Layout.bottomRowHorizontalPadding)
    .padding(.bottom, Layout.bottomRowBottomPadding)
  }
}
