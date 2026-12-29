import SwiftUI

/// Margins, spacing, sizes and colors shared by every screen.
///
/// Values come from the mockups (420 × 912 pt) and are marked "Proposed" in the spec
/// until the visual refinement is done (open question 3).
enum Layout {
  // MARK: Spacing
  /// Space between the screen edge and the photo grid.
  static let sideMargin: CGFloat = 32
  /// Space between photos in the 2 and 3 column grids.
  static let gridSpacing: CGFloat = 14
  /// Space between photos (or empty squares) in the one column grid.
  static let singleColumnSpacing: CGFloat = 30
  /// Width of the one column grid, as a fraction of the screen width.
  static let singleColumnWidthFraction: CGFloat = 0.64
  /// Space between the top row and the first photo.
  static let gridTopPadding: CGFloat = 36

  // MARK: Controls
  /// Smallest allowed tap target (Human Interface Guidelines).
  static let minimumTapTarget: CGFloat = 44
  /// Diameter of the gray circle behind `CircleIconButton`.
  static let circleButtonDiameter: CGFloat = 48
  /// Point size of the symbols in `CornerIconButton`.
  static let cornerIconSize: CGFloat = 34
  /// Diameter of the visible `RemoveBadge`; its tap target is larger.
  static let removeBadgeDiameter: CGFloat = 28
  /// Distance from a photo's lower right corner to the badge's center.
  static let removeBadgeInset = CGSize(width: 24, height: 22)
  /// Distance from a photo's upper right corner to the edge of the `BestPhotoBadge`.
  static let bestPhotoBadgeInset: CGFloat = 8
  static let photoCornerRadius: CGFloat = 3

  // MARK: Rows
  static let topRowHorizontalPadding: CGFloat = 24
  static let topRowTopPadding: CGFloat = 29
  static let bottomRowHorizontalPadding: CGFloat = 28
  /// Space between the bottom row and the bottom safe area. Zero matches the mockups.
  static let bottomRowBottomPadding: CGFloat = 0

  // MARK: Saved message
  /// Space between "Saved to Photos" and the bottom of the screen, above the bottom row.
  static let savedMessageBottomPadding: CGFloat = 100

  // MARK: Final Take
  /// Moves the title and image up from the exact vertical center, as in the mockup.
  static let finalTakeContentLift: CGFloat = 80

  // MARK: About
  /// Share of the screen width used by the app icon.
  static let aboutIconWidthFraction: CGFloat = 0.33
  static let aboutFooterWidthFraction: CGFloat = 0.78

  // MARK: Colors
  /// The background of every screen, `#1c1c1e`: Home, Final Take and About.
  static let screenBackground = Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255)
  /// The About sheet uses the same color as the other screens.
  static let aboutBackground = screenBackground
  /// Opacity of the black layer behind the generating overlay's progress bar and Cancel button.
  static let overlayDimOpacity: Double = 0.94
  /// Opacity of a disabled `CornerIconButton`, as in `home-no-photos.png`.
  static let disabledOpacity: Double = 0.3
}
