import CoreGraphics

/// How the Home grid is arranged for a given number of photos.
enum HomeGridLayout {
  /// Columns by photo count: 1–2 → 1, 3–6 → 2, 7–10 → 3.
  static func columnCount(forPhotoCount photoCount: Int) -> Int {
    switch photoCount {
    case ..<3: 1
    case 3...6: 2
    default: 3
    }
  }

  /// Splits `items` into rows of `columnCount`. The last row may be shorter; the view centers it.
  static func rows<Item>(of items: [Item], columnCount: Int) -> [[Item]] {
    guard columnCount > 0 else { return [] }
    return stride(from: 0, to: items.count, by: columnCount).map {
      Array(items[$0..<min($0 + columnCount, items.count)])
    }
  }

  /// Space between cells, in both directions.
  static func spacing(forColumnCount columnCount: Int) -> CGFloat {
    columnCount == 1 ? Layout.singleColumnSpacing : Layout.gridSpacing
  }

  /// Side length of one square cell. One column uses a fraction of the width;
  /// more columns share the width between the side margins.
  static func cellSide(containerWidth: CGFloat, columnCount: Int) -> CGFloat {
    if columnCount <= 1 {
      return (containerWidth * Layout.singleColumnWidthFraction).rounded(.down)
    }
    let gaps = spacing(forColumnCount: columnCount) * CGFloat(columnCount - 1)
    let usable = containerWidth - Layout.sideMargin * 2 - gaps
    return (usable / CGFloat(columnCount)).rounded(.down)
  }
}
