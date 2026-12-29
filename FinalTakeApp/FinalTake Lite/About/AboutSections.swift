import SwiftUI

/// App icon, name and version.
struct AboutAppBlock: View {
  let screenWidth: CGFloat
  
  var body: some View {
    VStack(spacing: 10) {
      Image("AboutIcon")
        .resizable()
        .scaledToFit()
        .frame(width: screenWidth * Layout.aboutIconWidthFraction)
        .accessibilityHidden(true)
      Text("FinalTake Lite")
        .font(.title2)
        .foregroundStyle(.white)
      Text("Version \(AppVersion.shortVersion) build \(AppVersion.buildNumber)")
        .font(.subheadline)
        .foregroundStyle(.white)
    }
  }
}

/// "Built in the… Ōkami Forge", its footer artwork and the venture line.
struct AboutCreditsBlock: View {
  let screenWidth: CGFloat
  
  var body: some View {
    VStack(spacing: 10) {
      Text("Built in the…")
        .font(.subheadline)
        .foregroundStyle(.white)
      Text("Ōkami Forge")
        .font(.title3)
        .foregroundStyle(.white)
      Image("OkamiForgeFooter")
        .resizable()
        .scaledToFit()
        .frame(width: screenWidth * Layout.aboutFooterWidthFraction)
        .accessibilityHidden(true)
      // The venture line is text on purpose: it is not part of the image file.
      Text("A Steven Lyles Venture")
        .font(.callout)
        .italic()
        .foregroundStyle(.white)
    }
  }
}

/// The feedback address as a `mailto:` link.
struct AboutFeedbackBlock: View {
  var body: some View {
    VStack(spacing: 10) {
      Text("Feedback & Issues:")
        .font(.subheadline)
        .foregroundStyle(.white)
      Text("[okami.forge@pm.me](mailto:okami.forge@pm.me)")
        .font(.body)
    }
  }
}
