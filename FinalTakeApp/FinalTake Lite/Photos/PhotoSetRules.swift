import FinalTakeCore
import Foundation

/// The rules for which photos are on Home. Plain functions, so they are easy to test.
enum PhotoSetRules {
  /// Auto-load keeps adding older photos while each was taken within this long of the one after it (Proposed).
  static let autoLoadGap: TimeInterval = 5 * 60
  /// Auto-load stops at this many photos.
  static let autoLoadLimit = 6

  /// Places left before the set reaches the engine's limit.
  static func freePlaces(whenHolding count: Int) -> Int {
    max(0, FinalTakeEngine.maximumImageCount - count)
  }

  /// The photos auto-load picks, given the library's newest photos (newest first).
  ///
  /// Starts with the newest photo and adds the next older one while it was taken within
  /// `autoLoadGap` of the photo before it. Stops at the first longer gap, at a photo
  /// without a date, or at `autoLoadLimit`. Returns an empty list if fewer than the
  /// engine's minimum qualify. The result is oldest first.
  static func autoLoadGroup(newestFirst: [LibraryPhoto]) -> [LibraryPhoto] {
    var group: [LibraryPhoto] = []
    for photo in newestFirst {
      if group.count == autoLoadLimit { break }
      if let previous = group.last {
        guard let date = photo.captureDate, let previousDate = previous.captureDate,
              previousDate.timeIntervalSince(date) <= autoLoadGap else { break }
      }
      group.append(photo)
    }
    guard group.count >= FinalTakeEngine.minimumImageCount else { return [] }
    return group.reversed()
  }

  /// Oldest first by capture date. A photo without a date goes last. Equal dates keep their order.
  static func inDisplayOrder(_ photos: [SelectedPhoto]) -> [SelectedPhoto] {
    photos.enumerated().sorted { first, second in
      switch (first.element.captureDate, second.element.captureDate) {
      case let (firstDate?, secondDate?):
        return firstDate != secondDate ? firstDate < secondDate : first.offset < second.offset
      case (_?, nil): return true
      case (nil, _?): return false
      case (nil, nil): return first.offset < second.offset
      }
    }.map(\.element)
  }

  /// Adds `additions` to `existing`, skipping duplicates and anything beyond the free places.
  /// The result is in display order.
  static func adding(_ additions: [SelectedPhoto], to existing: [SelectedPhoto]) -> [SelectedPhoto] {
    var knownIdentifiers = Set(existing.map(\.id))
    var accepted: [SelectedPhoto] = []
    for photo in additions where accepted.count < freePlaces(whenHolding: existing.count) {
      if knownIdentifiers.insert(photo.id).inserted { accepted.append(photo) }
    }
    return inDisplayOrder(existing + accepted)
  }
}
