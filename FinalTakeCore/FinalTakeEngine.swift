import Foundation

/// The one call the app makes. Runs the whole pipeline on the device: detect, score, match, choose the base, swap
/// and judge.
///
/// ```swift
/// let output = try await FinalTakeEngine().generate(from: inputs) { fraction in
///   print("\(Int(fraction * 100))%")
/// }
/// ```
public struct FinalTakeEngine: Sendable {
  public static let minimumImageCount = 2
  public static let maximumImageCount = 10

  /// Share of the progress bar given to face detection, the slowest step.
  private static let detectionShare = 0.7
  private let thresholds: Thresholds

  public init(thresholds: Thresholds = Thresholds()) {
    self.thresholds = thresholds
  }

  /// Builds the Final Take from 2 to 10 photos. Throws only `FinalTakeError`. Cancel the surrounding `Task` to stop.
  /// - Parameter progress: called with increasing values from 0 to 1, off the main thread.
  ///
  /// Async and not tied to an actor, so Swift runs it off the main thread. If this package later turns on the
  /// `NonisolatedNonsendingByDefault` feature, mark this `@concurrent` or it will block the caller.
  public func generate(from inputs: [FinalTakeInput],
                       progress: @escaping @Sendable (Double) -> Void) async throws -> FinalTakeOutput {
    do {
      return try run(inputs, progress: progress)
    } catch let error as FinalTakeError {
      throw error
    } catch is CancellationError {
      throw FinalTakeError.cancelled
    } catch {
      throw FinalTakeError.internalFailure(String(describing: error))
    }
  }

  private func run(_ inputs: [FinalTakeInput], progress: (Double) -> Void) throws -> FinalTakeOutput {
    try Self.checkCount(inputs.count)
    try Task.checkCancellation()
    progress(0)
    let photos = inputs.enumerated().map { index, input in
      SessionPhoto(id: index, name: input.id, image: input.image, captureDate: input.captureDate)
    }
    let faces = try detectFaces(in: photos, progress: progress)
    guard !faces.isEmpty else { throw FinalTakeError.noFacesDetected }

    let scores = FaceScorer.score(faces: faces, thresholds: thresholds)
    let people = try PersonMatcher.match(photos: photos, faces: faces, scores: scores,
                                         maxAppearanceDistance: thresholds.maxAppearanceDistance)
    progress(0.8)
    let decision = try Self.chooseBase(photos: photos, faces: faces, scores: scores, people: people)
    let result = try FinalTakeBuilder.build(photos: photos, faces: faces, scores: scores, people: people,
                                            decision: decision, thresholds: thresholds, judge: true)
    try Task.checkCancellation()
    progress(1)
    return Self.output(from: result, decision: decision, baseImageID: inputs[result.basePhotoID].id,
                       matchDistances: people.appearanceDistanceByFace.values.sorted(),
                       matches: Self.faceMatches(of: people, inputs: inputs))
  }

  /// Every matched face with its person, photo and distance, so a large distance can be traced to its photos.
  static func faceMatches(of people: PeopleMatch, inputs: [FinalTakeInput]) -> [FaceMatch] {
    people.people.flatMap { person in
      person.faceByPhoto.sorted { $0.key < $1.key }.map { photoID, faceID in
        FaceMatch(personLabel: person.label, imageID: inputs[photoID].id,
                  distance: people.appearanceDistanceByFace[faceID])
      }
    }
  }

  private func detectFaces(in photos: [SessionPhoto], progress: (Double) -> Void) throws -> [DetectedFace] {
    var faces: [DetectedFace] = []
    for (index, photo) in photos.enumerated() {
      try Task.checkCancellation()
      let startID = faces.count
      let found = try autoreleasepool {
        try FaceDetector.detect(in: photo, startID: startID, tiles: thresholds.detectionTiles)
      }
      faces += found
      progress(Self.detectionShare * Double(index + 1) / Double(photos.count))
    }
    return faces
  }

  static func checkCount(_ count: Int) throws {
    if count < minimumImageCount { throw FinalTakeError.notEnoughImages(minimum: minimumImageCount) }
    if count > maximumImageCount { throw FinalTakeError.tooManyImages(maximum: maximumImageCount) }
  }

  /// The base photo, or `scenesDoNotMatch` when nobody appears in two photos or there is no group.
  static func chooseBase(photos: [SessionPhoto], faces: [DetectedFace], scores: [Int: FaceScore],
                         people: PeopleMatch) throws -> BaseDecision {
    let someoneRepeats = people.people.contains(where: { $0.faceByPhoto.count >= 2 })
    guard someoneRepeats, let decision = BaseSelector.choose(photos: photos, faces: faces, scores: scores,
                                                             people: people) else {
      throw FinalTakeError.scenesDoNotMatch
    }
    return decision
  }

  static func output(from result: FinalTakeResult, decision: BaseDecision, baseImageID: String,
                     matchDistances: [Double] = [], matches: [FaceMatch] = []) -> FinalTakeOutput {
    let missingCount = decision.missing.count
    let unimprovedCount = result.unfixed.filter { !decision.missing.contains($0.personID) }.count
    let outcome: FinalTakeOutput.Outcome = !result.accepted.isEmpty ? .improved
      : result.unfixed.isEmpty ? .alreadyBest : .couldNotImprove
    return FinalTakeOutput(image: result.image, baseImageID: baseImageID, outcome: outcome,
                           improvedFaceCount: result.accepted.count, unimprovedFaceCount: unimprovedCount,
                           missingPersonCount: missingCount, matchDistances: matchDistances,
                           matches: matches, details: result)
  }
}
