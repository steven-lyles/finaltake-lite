import SwiftUI

/// A white SF Symbol with no background and a 44 pt tap target.
/// Used for Reset and for every bottom row button. Dimmed when disabled.
struct CornerIconButton: View {
  let systemImage: String
  let accessibilityLabel: LocalizedStringKey
  let action: () -> Void

  @Environment(\.isEnabled) private var isEnabled

  var body: some View {
    Button(action: action) {
      Image(systemName: systemImage)
        .font(.system(size: Layout.cornerIconSize, weight: .light))
        .foregroundStyle(.white)
        .opacity(isEnabled ? 1 : Layout.disabledOpacity)
        .frame(minWidth: Layout.minimumTapTarget, minHeight: Layout.minimumTapTarget)
        .contentShape(Rectangle())
    }
    .buttonStyle(.plain)
    .accessibilityLabel(accessibilityLabel)
  }
}

#Preview {
  HStack(spacing: 24) {
    CornerIconButton(systemImage: "wand.and.sparkles", accessibilityLabel: "Generate") {}
    CornerIconButton(systemImage: "wand.and.sparkles", accessibilityLabel: "Generate") {}
      .disabled(true)
  }
  .padding()
  .background(.black)
}
