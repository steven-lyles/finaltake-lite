import Testing
@testable import FinalTakeCore

struct PersonMatcherTests {
  /// Three people in two photos. Faces 0-2 are in photo 0 and faces 3-5 in photo 1, shifted a little.
  private let photos = [TestFixtures.photo(0), TestFixtures.photo(1)]
  private let faces = [
    TestFixtures.face(0, photo: 0, x: 100), TestFixtures.face(1, photo: 0, x: 400), TestFixtures.face(2, photo: 0, x: 700),
    TestFixtures.face(3, photo: 1, x: 120), TestFixtures.face(4, photo: 1, x: 420), TestFixtures.face(5, photo: 1, x: 720),
  ]

  private func match(limit: Double, distance: @escaping (Int, Int) -> Double?) throws -> PeopleMatch {
    let scores = TestFixtures.scores(faces.map { TestFixtures.score($0.id) })
    return try PersonMatcher.match(photos: photos, faces: faces, scores: scores, maxCost: 2.5,
                                   maxAppearanceDistance: limit, distance: distance)
  }

  @Test func samePeopleAreMatchedAcrossPhotos() throws {
    let result = try match(limit: 0.8) { first, second in second - first == 3 ? 0.3 : 1.0 }
    #expect(result.people.map(\.faceByPhoto) == [[0: 0, 1: 3], [0: 1, 1: 4], [0: 2, 1: 5]])
    #expect(result.appearanceDistanceByFace == [3: 0.3, 4: 0.3, 5: 0.3])
  }

  /// The debug log uses these to show which photos a large distance belongs to.
  @Test func faceMatchesNameEachPersonsPhotoAndDistance() throws {
    let result = try match(limit: 0.8) { first, second in second - first == 3 ? 0.3 : 1.0 }
    let inputs = ["a", "b"].map { FinalTakeInput(id: $0, image: TestFixtures.image()) }
    let matches = FinalTakeEngine.faceMatches(of: result, inputs: inputs)
    #expect(matches.count == 6)
    #expect(matches.first == FaceMatch(personLabel: "P1", imageID: "a", distance: nil))
    #expect(matches[1] == FaceMatch(personLabel: "P1", imageID: "b", distance: 0.3))
  }

  @Test func strangersAreKeptApartByTheAppearanceLimit() throws {
    let result = try match(limit: 0.8) { _, _ in 1.0 }
    #expect(result.people.count == 6)
    #expect(result.people.allSatisfy { $0.faceByPhoto.count == 1 })
  }

  /// Documents why the limit must be calibrated: with it off, strangers in the same positions are matched.
  @Test func strangersAreMatchedWhenTheLimitIsOff() throws {
    let result = try match(limit: 0) { _, _ in 1.0 }
    #expect(result.people.count == 3)
  }
}
