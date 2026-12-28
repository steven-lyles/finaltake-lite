import XCTest

/// Milestone 1 navigation tests: the arrows on Home that need no photo access and no engine.
final class FinalTake_LiteUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  /// Launches the app. `-seedSamplePhotos` (debug builds only) starts Home with the six sample photos.
  @MainActor
  private func launchApp(withPhotos: Bool) -> XCUIApplication {
    let app = XCUIApplication()
    if withPhotos { app.launchArguments += ["-seedSamplePhotos"] }
    app.launch()
    return app
  }

  /// Flowchart: Home ── info ──► About sheet ── ✓ ──► Home.
  @MainActor
  func testAboutOpensAndCloses() throws {
    let app = launchApp(withPhotos: true)
    XCTAssertTrue(app.staticTexts["Selected Photos"].exists)

    app.buttons["About"].tap()
    XCTAssertTrue(app.staticTexts["FinalTake Lite"].waitForExistence(timeout: 5))
    XCTAssertTrue(app.buttons["Done"].exists)

    app.buttons["Done"].tap()
    XCTAssertTrue(app.staticTexts["FinalTake Lite"].waitForNonExistence(timeout: 5))
    XCTAssertTrue(app.staticTexts["Selected Photos"].exists)
  }

  /// Flowchart: Home ── reset ──► Home, no photos. Reset and Generate end up disabled.
  @MainActor
  func testResetLeadsToTheNoPhotosScreen() throws {
    let app = launchApp(withPhotos: true)
    XCTAssertTrue(app.buttons["Clear photos"].isEnabled)
    XCTAssertTrue(app.buttons["Generate Final Take"].isEnabled)
    XCTAssertFalse(app.staticTexts["Add at least 2 photos"].exists)

    app.buttons["Clear photos"].tap()

    XCTAssertTrue(app.staticTexts["Add at least 2 photos"].waitForExistence(timeout: 5))
    XCTAssertFalse(app.buttons["Clear photos"].isEnabled)
    XCTAssertFalse(app.buttons["Generate Final Take"].isEnabled)
  }

  /// With no photos, the app starts on the no-photos screen.
  @MainActor
  func testLaunchWithoutPhotosShowsTheNoPhotosScreen() throws {
    let app = launchApp(withPhotos: false)
    XCTAssertTrue(app.staticTexts["Add at least 2 photos"].exists)
    XCTAssertFalse(app.buttons["Generate Final Take"].isEnabled)
  }
}
