import FinalTakeCore
import SwiftUI

/// "FinalTake can only see the photos you selected." with Choose More and a close button.
struct LimitedAccessNotice: View {
  let onChooseMore: () -> Void
  let onDismiss: () -> Void

  var body: some View {
    HStack(alignment: .center, spacing: 12) {
      VStack(alignment: .leading, spacing: 6) {
        Text("FinalTake can only see the photos you selected.")
          .font(.subheadline)
          .foregroundStyle(.white.opacity(0.8))
        Button("Choose More", action: onChooseMore)
          .font(.subheadline.weight(.semibold))
      }
      Spacer(minLength: 0)
      Button(action: onDismiss) {
        Image(systemName: "xmark")
          .font(.subheadline.weight(.semibold))
          .foregroundStyle(.white.opacity(0.8))
          .frame(minWidth: Layout.minimumTapTarget, minHeight: Layout.minimumTapTarget)
          .contentShape(Rectangle())
      }
      .accessibilityLabel("Dismiss")
    }
    .padding(.horizontal, Layout.sideMargin)
    .padding(.top, 8)
  }
}

/// The no-photos message for denied access, with a button to Settings. The picker still works.
struct PhotoAccessDeniedNotice: View {
  let onOpenSettings: () -> Void

  var body: some View {
    VStack(spacing: 8) {
      Text("Allow photo access to load your latest shots automatically.")
        .font(.subheadline)
        .foregroundStyle(.white.opacity(0.8))
        .multilineTextAlignment(.center)
      Button("Open Settings", action: onOpenSettings)
        .font(.subheadline.weight(.semibold))
    }
    .padding(.horizontal, Layout.sideMargin)
    .padding(.bottom, 8)
  }
}

/// "10 photos is the limit. Remove one to add another." Shown while the set is full.
struct PhotoLimitHint: View {
  var body: some View {
    Text("\(FinalTakeEngine.maximumImageCount) photos is the limit. Remove one to add another.")
      .font(.subheadline)
      .foregroundStyle(.white.opacity(0.8))
      .multilineTextAlignment(.center)
      .padding(.horizontal, Layout.sideMargin)
      .padding(.vertical, 8)
  }
}
