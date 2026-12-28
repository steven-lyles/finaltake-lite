import SwiftUI

/// The About sheet: app icon, version, credits and the feedback address.
struct AboutView: View {
  let onClose: () -> Void

  var body: some View {
    GeometryReader { proxy in
      VStack(spacing: 0) {
        titleBar
        Spacer(minLength: 16)
        AboutAppBlock(screenWidth: proxy.size.width)
        Spacer(minLength: 16)
        AboutCreditsBlock(screenWidth: proxy.size.width)
        Spacer(minLength: 16)
        AboutFeedbackBlock()
        Spacer(minLength: 16)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    .background(Layout.aboutBackground.ignoresSafeArea())
    .presentationBackground(Layout.aboutBackground)
  }

  private var titleBar: some View {
    ZStack {
      Text("About")
        .font(.title3)
        .foregroundStyle(.white)
        .accessibilityAddTraits(.isHeader)
      HStack {
        Spacer()
        CircleIconButton(systemImage: "checkmark", accessibilityLabel: "Done", action: onClose)
      }
    }
    .padding(.horizontal, Layout.topRowHorizontalPadding)
    .padding(.top, Layout.topRowTopPadding / 2)
  }
}
