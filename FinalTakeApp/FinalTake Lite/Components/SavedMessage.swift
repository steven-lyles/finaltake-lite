import SwiftUI

/// "Saved to Photos", shown for a moment on Home after the Final Take was saved.
struct SavedMessage: View {
  var body: some View {
    Text("Saved to Photos")
      .font(.headline)
      .foregroundStyle(.white)
      .padding(.horizontal, 20)
      .padding(.vertical, 12)
      .background(.thinMaterial, in: Capsule())
      .accessibilityAddTraits(.isStaticText)
  }
}

#Preview {
  ZStack {
    Layout.screenBackground.ignoresSafeArea()
    SavedMessage()
  }
}
