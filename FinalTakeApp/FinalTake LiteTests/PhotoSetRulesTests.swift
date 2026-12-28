import Foundation
import Testing
import UIKit
@testable import FinalTake_Lite

/// Test helpers for photos taken at known times.
enum PhotoFixtures {
  static let start = Date(timeIntervalSinceReferenceDate: 800_000_000)

  /// A library photo taken `seconds` after `start`.
  static func libraryPhoto(_ name: String, at seconds: Double?) -> LibraryPhoto {
    LibraryPhoto(id: name, captureDate: seconds.map { start.addingTimeInterval($0) })
  }

  static func selectedPhoto(_ name: String, at seconds: Double?) -> SelectedPhoto {
    SelectedPhoto(id: name, thumbnail: UIImage(), captureDate: seconds.map { start.addingTimeInterval($0) })
  }
}

/// Auto-load: the newest photos taken within 5 minutes of each other, at most 6 (spec, Home).
@MainActor
struct AutoLoadGroupingTests {
  private func group(_ secondsNewestFirst: [Double?]) -> [String] {
    let photos = secondsNewestFirst.enumerated().map { PhotoFixtures.libraryPhoto("p\($0.offset)", at: $0.element) }
    return PhotoSetRules.autoLoadGroup(newestFirst: photos).map(\.id)
  }

  @Test func groupsPhotosTakenCloseTogetherAndReturnsOldestFirst() {
    #expect(group([100, 80, 60]) == ["p2", "p1", "p0"])
  }

  @Test func stopsAtTheFirstGapLongerThanFiveMinutes() {
    #expect(group([1000, 990, 980, 100]) == ["p2", "p1", "p0"])
  }

  @Test func aGapOfExactlyFiveMinutesStillQualifies() {
    #expect(group([300, 0]) == ["p1", "p0"])
    #expect(group([301, 0]).isEmpty)
  }

  @Test func gapsAreMeasuredFromThePhotoBefore_notFromTheNewest() {
    // Each step is 4 minutes, so the set spans 12 minutes but every step qualifies.
    #expect(group([720, 480, 240, 0]) == ["p3", "p2", "p1", "p0"])
  }

  @Test func stopsAtSixPhotos() {
    #expect(group([70, 60, 50, 40, 30, 20, 10, 0]) == ["p5", "p4", "p3", "p2", "p1", "p0"])
  }

  @Test func fewerThanTwoQualifyingPhotosLoadNothing() {
    #expect(group([]).isEmpty)
    #expect(group([100]).isEmpty)
    #expect(group([10_000, 0]).isEmpty)
  }

  @Test func aPhotoWithoutADateEndsTheGroup() {
    #expect(group([100, 90, nil, 80]) == ["p1", "p0"])
  }
}

/// Order, free places and duplicates (spec, Home and Photo picker).
@MainActor
struct PhotoSetRulesTests {
  @Test func freePlacesAreTenMinusThePhotosOnHome() {
    #expect(PhotoSetRules.freePlaces(whenHolding: 0) == 10)
    #expect(PhotoSetRules.freePlaces(whenHolding: 6) == 4)
    #expect(PhotoSetRules.freePlaces(whenHolding: 10) == 0)
    #expect(PhotoSetRules.freePlaces(whenHolding: 12) == 0)
  }

  @Test func photosAreOrderedOldestFirstWithUndatedPhotosLast() {
    let photos = [
      PhotoFixtures.selectedPhoto("undated-1", at: nil),
      PhotoFixtures.selectedPhoto("newest", at: 30),
      PhotoFixtures.selectedPhoto("undated-2", at: nil),
      PhotoFixtures.selectedPhoto("oldest", at: 10),
    ]
    #expect(PhotoSetRules.inDisplayOrder(photos).map(\.id) == ["oldest", "newest", "undated-1", "undated-2"])
  }

  @Test func addingSkipsPhotosAlreadyOnHome() {
    let existing = [PhotoFixtures.selectedPhoto("a", at: 10), PhotoFixtures.selectedPhoto("b", at: 20)]
    let additions = [PhotoFixtures.selectedPhoto("b", at: 20), PhotoFixtures.selectedPhoto("c", at: 5)]
    #expect(PhotoSetRules.adding(additions, to: existing).map(\.id) == ["c", "a", "b"])
  }

  @Test func addingSkipsDuplicatesWithinTheSelectionToo() {
    let additions = [PhotoFixtures.selectedPhoto("a", at: 1), PhotoFixtures.selectedPhoto("a", at: 1)]
    #expect(PhotoSetRules.adding(additions, to: []).count == 1)
  }

  @Test func addingStopsAtTheLimit() {
    let existing = (0..<8).map { PhotoFixtures.selectedPhoto("old-\($0)", at: Double($0)) }
    let additions = (0..<5).map { PhotoFixtures.selectedPhoto("new-\($0)", at: Double(100 + $0)) }
    let result = PhotoSetRules.adding(additions, to: existing)
    #expect(result.count == 10)
    #expect(result.suffix(2).map(\.id) == ["new-0", "new-1"])
  }

  @Test func duplicatesDoNotUseUpFreePlaces() {
    let existing = (0..<9).map { PhotoFixtures.selectedPhoto("p\($0)", at: Double($0)) }
    let additions = [PhotoFixtures.selectedPhoto("p0", at: 0), PhotoFixtures.selectedPhoto("fresh", at: 50)]
    #expect(PhotoSetRules.adding(additions, to: existing).count == 10)
  }
}
