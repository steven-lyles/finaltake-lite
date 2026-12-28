import SwiftUI

/// The "no photos" state: two empty outlined squares, as in `home-no-photos.png`.
/// The hint text is shown by `HomeView`, because it also appears with one photo.
struct EmptyPhotosView: View {
  let containerWidth: CGFloat

  var body: some View {
    let side = HomeGridLayout.cellSide(containerWidth: containerWidth, columnCount: 1)
    VStack(spacing: Layout.singleColumnSpacing) {
      ForEach(0..<2, id: \.self) { _ in
        Rectangle()
          .strokeBorder(.white.opacity(0.8), lineWidth: 1)
          .frame(width: side, height: side)
      }
    }
    .frame(maxWidth: .infinity)
    .accessibilityHidden(true)
  }
}
