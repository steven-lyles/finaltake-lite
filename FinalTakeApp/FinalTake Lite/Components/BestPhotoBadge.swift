import SwiftUI

/// A gold `star.fill` on a blue circle with a white outline. It marks the photo the engine found to be
/// the best one. It is the same size as `RemoveBadge` but can't be tapped.
struct BestPhotoBadge: View {
  var body: some View {
    Image(systemName: "star.fill")
      .font(.system(size: 13, weight: .bold))
      .foregroundStyle(Color(red: 1, green: 0.84, blue: 0))
      .frame(width: Layout.removeBadgeDiameter, height: Layout.removeBadgeDiameter)
      .background(Color.blue, in: Circle())
      .overlay(Circle().strokeBorder(.white, lineWidth: 2))
      .accessibilityLabel("Best photo")
  }
}

#Preview {
  BestPhotoBadge()
    .padding()
    .background(.black)
}
