import SwiftUI

/// Full-screen overlay shown while the engine runs: a progress bar and Cancel.
/// It covers Home, so it uses standard iOS components and has no mockup.
struct GeneratingOverlay: View {
  /// Progress from 0 to 1.
  let progress: Double
  let onCancel: () -> Void

  var body: some View {
    ZStack {
      // Nearly opaque, so nothing on Home shows through behind the controls.
      Color.black.opacity(Layout.overlayDimOpacity).ignoresSafeArea()
      VStack(spacing: 24) {
        Text("Creating your Final Take")
          .font(.title3)
          .foregroundStyle(.white)
          .multilineTextAlignment(.center)
        ProgressView(value: progress)
          .tint(.white)
          .accessibilityLabel("Creating your Final Take")
          .accessibilityValue(progress.formatted(.percent.precision(.fractionLength(0))))
        Button("Cancel", action: onCancel)
          .buttonStyle(.bordered)
          .tint(.white)
          .frame(minHeight: Layout.minimumTapTarget)
      }
      .padding(.horizontal, Layout.sideMargin * 1.5)
    }
    .accessibilityAddTraits(.isModal)
  }
}
