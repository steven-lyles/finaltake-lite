import SwiftUI

/// The result screen. It has exactly two exits: Save and Start over.
struct FinalTakeView: View {
  let image: UIImage
  /// A short line for partial results; see `PartialResultMessage`.
  let partialMessage: String?
  /// True while saving: both buttons are disabled.
  let isSaving: Bool
  let onSave: () -> Void
  let onStartOver: () -> Void

  var body: some View {
    VStack(spacing: 0) {
      Spacer(minLength: 0)
      content
        .padding(.bottom, Layout.finalTakeContentLift)
      Spacer(minLength: 0)
      bottomRow
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Layout.screenBackground.ignoresSafeArea())
  }

  private var content: some View {
    VStack(spacing: 28) {
      Text("The Final Take")
        .font(.largeTitle)
        .foregroundStyle(.white)
        .multilineTextAlignment(.center)
        .padding(.horizontal, Layout.sideMargin)
        .accessibilityAddTraits(.isHeader)
      Image(uiImage: image)
        .resizable()
        .scaledToFit()
        .frame(maxWidth: .infinity)
        .accessibilityLabel("Your Final Take")
      if let partialMessage {
        Text(partialMessage)
          .font(.subheadline)
          .foregroundStyle(.secondary)
          .multilineTextAlignment(.center)
          .padding(.horizontal, Layout.sideMargin)
      }
    }
  }

  private var bottomRow: some View {
    HStack {
      CornerIconButton(systemImage: "arrow.forward.folder", accessibilityLabel: "Save to Photos", action: onSave)
      Spacer()
      CornerIconButton(systemImage: "arrow.clockwise", accessibilityLabel: "Start over", action: onStartOver)
    }
    .disabled(isSaving)
    .padding(.horizontal, Layout.bottomRowHorizontalPadding)
    .padding(.bottom, Layout.bottomRowBottomPadding)
  }
}
