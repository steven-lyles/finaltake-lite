import SwiftUI

/// An SF Symbol in a gray circle. Used for About (`info`) and the About sheet's `checkmark`.
struct CircleIconButton: View {
  let systemImage: String
  let accessibilityLabel: LocalizedStringKey
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.title2)
        .foregroundStyle(.white)
        .frame(width: Layout.circleButtonDiameter, height: Layout.circleButtonDiameter)
        .background(Color(.systemGray5), in: Circle())
        .frame(minWidth: Layout.minimumTapTarget, minHeight: Layout.minimumTapTarget)
        .contentShape(Circle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(accessibilityLabel)
  }
}

#Preview {
  HStack(spacing: 24) {
    CircleIconButton(systemImage: "info", accessibilityLabel: "About") {}
    CircleIconButton(systemImage: "checkmark", accessibilityLabel: "Done") {}
  }
  .padding()
  .background(.black)
}
