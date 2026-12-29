import SwiftUI

/// The selected photos as square, aspect-fill thumbnails. A last row that isn't full is centered.
struct PhotoGridView: View {
  let photos: [SelectedPhoto]
  let containerWidth: CGFloat
  /// The photo marked with a star after an "already best" result, if any.
  var bestPhotoID: String?
  let onRemove: (SelectedPhoto) -> Void

  private var columnCount: Int { HomeGridLayout.columnCount(forPhotoCount: photos.count) }
  private var side: CGFloat {
    HomeGridLayout.cellSide(containerWidth: containerWidth, columnCount: columnCount)
  }

  var body: some View {
    let spacing = HomeGridLayout.spacing(forColumnCount: columnCount)
    VStack(spacing: spacing) {
      ForEach(HomeGridLayout.rows(of: photos, columnCount: columnCount), id: \.first?.id) { row in
        HStack(spacing: spacing) {
          ForEach(row) { photo in
            PhotoCell(photo: photo, side: side, isBest: photo.id == bestPhotoID) { onRemove(photo) }
          }
        }
      }
    }
    .frame(maxWidth: .infinity)
  }
}

/// One thumbnail with its remove badge at the lower right, and a star at the upper right if it is the best one.
private struct PhotoCell: View {
  let photo: SelectedPhoto
  let side: CGFloat
  let isBest: Bool
  let onRemove: () -> Void

  var body: some View {
    Image(uiImage: photo.thumbnail)
      .resizable()
      .scaledToFill()
      .frame(width: side, height: side)
      .clipShape(RoundedRectangle(cornerRadius: Layout.photoCornerRadius))
      .accessibilityLabel("Selected photo")
      .overlay(alignment: .bottomTrailing) {
        RemoveBadge(action: onRemove)
          .offset(badgeOffset)
      }
      .overlay(alignment: .topTrailing) {
        if isBest {
          BestPhotoBadge().padding(Layout.bestPhotoBadgeInset)
        }
      }
  }

  /// The badge's 44 pt tap area sits in the corner; this moves its center to the mockup's position.
  private var badgeOffset: CGSize {
    CGSize(
      width: Layout.minimumTapTarget / 2 - Layout.removeBadgeInset.width,
      height: Layout.minimumTapTarget / 2 - Layout.removeBadgeInset.height
    )
  }
}
