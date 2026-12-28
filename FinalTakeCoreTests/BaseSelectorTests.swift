import Testing
@testable import FinalTakeCore

struct BaseSelectorTests {
  private let photos = (0..<3).map { TestFixtures.photo($0) }

  @Test func picksThePhotoNeedingTheFewestFixes() throws {
    let faces = (0..<3).map { TestFixtures.face($0, photo: $0, x: 100) }
    let scores = TestFixtures.scores([
      TestFixtures.score(0, acceptable: false), TestFixtures.score(1), TestFixtures.score(2, acceptable: false),
    ])
    let decision = try #require(BaseSelector.choose(photos: photos, faces: faces, scores: scores,
                                                    people: TestFixtures.people([[0: 0, 1: 1, 2: 2]])))
    #expect(decision.basePhotoID == 1)
    #expect(decision.needsFix.isEmpty)
  }

  /// Regression: three unrelated photos used to be reported as "everyone looks good".
  @Test func noGroupMeansNoBase() {
    let faces = (0..<3).map { TestFixtures.face($0, photo: $0, x: 100) }
    let scores = TestFixtures.scores((0..<3).map { TestFixtures.score($0) })
    let strangers = TestFixtures.people([[0: 0], [1: 1], [2: 2]])
    #expect(BaseSelector.choose(photos: photos, faces: faces, scores: scores, people: strangers) == nil)
    #expect(throws: FinalTakeError.scenesDoNotMatch) {
      try FinalTakeEngine.chooseBase(photos: photos, faces: faces, scores: scores, people: strangers)
    }
  }

  @Test func twoPhotosOfDifferentPeopleDoNotMatch() {
    let faces = (0..<2).map { TestFixtures.face($0, photo: $0, x: 100) }
    let scores = TestFixtures.scores((0..<2).map { TestFixtures.score($0) })
    #expect(throws: FinalTakeError.scenesDoNotMatch) {
      try FinalTakeEngine.chooseBase(photos: Array(photos.prefix(2)), faces: faces, scores: scores,
                                         people: TestFixtures.people([[0: 0], [1: 1]]))
    }
  }

  @Test func passerByInOnePhotoIsIgnored() throws {
    let people = TestFixtures.people([[0: 0, 1: 1, 2: 2], [1: 3]])
    #expect(BaseSelector.coreGroup(people: people, photoCount: 3).map(\.id) == [0])
  }
}
