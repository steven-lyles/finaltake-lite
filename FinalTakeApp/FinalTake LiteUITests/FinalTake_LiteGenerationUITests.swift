import XCTest

/// Flowchart: Home ── generate ──► Generating overlay ── Cancel ──► Home, and
/// Generate ──► FINAL TAKE ── start over ──► Home.
///
/// These run the real engine on the six sample photos, so they need an iPhone: Vision requests can
/// fail in the Simulator (spec, Testing). On the Simulator they are skipped.
final class FinalTake_LiteGenerationUITests: XCTestCase {
  /// The engine takes a few seconds on a recent iPhone; older ones take longer.
  private let generationTimeout: TimeInterval = 120

  override func setUpWithError() throws {
    continueAfterFailure = false
    #if targetEnvironment(simulator)
    throw XCTSkip("Generation runs the real engine, which needs a real iPhone.")
    #endif
  }

  /// Launches with the six sample photos in the scripted library, so they auto-load onto Home.
  @MainActor
  private func launchWithSamplePhotos() -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments += ["-seedSamplePhotos", "-fakePhotoAccess", "full"]
    app.launch()
    return app
  }

  private func photoCount(in app: XCUIApplication) -> Int {
    app.buttons.matching(identifier: "Remove photo").count
  }

  /// Taps Generate and waits for the Final Take screen.
  @MainActor
  private func generateFinalTake(in app: XCUIApplication) {
    XCTAssertTrue(app.buttons["Generate Final Take"].waitForExistence(timeout: 10))
    app.buttons["Generate Final Take"].tap()
    XCTAssertTrue(app.staticTexts["The Final Take"].waitForExistence(timeout: generationTimeout),
                  "Final Take did not open. If an alert came up, the sample photos gave no improvement.")
  }

  /// Generate ──► Generating overlay ──► FINAL TAKE, which has exactly two exits.
  @MainActor
  func testGenerateOpensFinalTake() throws {
    let app = launchWithSamplePhotos()
    generateFinalTake(in: app)

    XCTAssertTrue(app.buttons["Save to Photos"].exists)
    XCTAssertTrue(app.buttons["Start over"].exists)
    XCTAssertFalse(app.staticTexts["Selected Photos"].exists, "Home must be hidden behind Final Take.")
  }

  /// Generating overlay ── Cancel ──► Home, with the same photos and no alert.
  @MainActor
  func testCancelReturnsToHomeWithTheSamePhotos() throws {
    let app = launchWithSamplePhotos()
    XCTAssertTrue(app.buttons["Generate Final Take"].waitForExistence(timeout: 10))
    let photosBefore = photoCount(in: app)
    XCTAssertEqual(photosBefore, 6)

    app.buttons["Generate Final Take"].tap()
    let cancel = app.buttons["Cancel"]
    XCTAssertTrue(cancel.waitForExistence(timeout: 5), "The generating overlay did not appear.")
    cancel.tap()

    XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Selected Photos"].exists)
    XCTAssertEqual(photoCount(in: app), photosBefore)
    XCTAssertFalse(app.alerts.firstMatch.waitForExistence(timeout: 3), "Cancel must not show an alert.")
    XCTAssertFalse(app.staticTexts["The Final Take"].exists)
  }

  /// FINAL TAKE ── start over ──► Home, image discarded, photos still there to generate again.
  @MainActor
  func testStartOverReturnsToHomeWithTheSamePhotos() throws {
    let app = launchWithSamplePhotos()
    generateFinalTake(in: app)

    app.buttons["Start over"].tap()

    XCTAssertTrue(app.staticTexts["Selected Photos"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.staticTexts["The Final Take"].exists)
    XCTAssertEqual(photoCount(in: app), 6)
    XCTAssertTrue(app.buttons["Generate Final Take"].isEnabled)
  }
}
