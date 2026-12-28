import SwiftUI

/// A white `xmark` on a blue circle with a white outline.
/// The visible badge is smaller than its 44 pt tap target.
struct RemoveBadge: View {
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: "xmark")
        .font(.system(size: 13, weight: .bold))
        .foregroundStyle(.white)
        .frame(width: Layout.removeBadgeDiameter, height: Layout.removeBadgeDiameter)
        .background(Color.blue, in: Circle())
        .overlay(Circle().strokeBorder(.white, lineWidth: 2))
        .frame(minWidth: Layout.minimumTapTarget, minHeight: Layout.minimumTapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel("Remove photo")
  }
}

#Preview {
  RemoveBadge {}
    .padding()
    .background(.black)
}
