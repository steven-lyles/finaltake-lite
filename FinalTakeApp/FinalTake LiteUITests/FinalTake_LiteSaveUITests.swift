import XCTest

/// Flowchart: FINAL TAKE ── save ──► saved to Photos ──► Home.
///
/// This runs the real engine and saves a real photo, so it needs an iPhone. Each run adds one new photo to that
/// iPhone's library. The first run triggers the system's "add photos" question, which the test allows.
final class FinalTake_LiteSaveUITests: XCTestCase {
  private let generationTimeout: TimeInterval = 120

  override func setUpWithError() throws {
    continueAfterFailure = false
    #if targetEnvironment(simulator)
    throw XCTSkip("Saving runs the real engine, which needs a real iPhone.")
    #endif
  }

  @MainActor
  private func launchWithSamplePhotos() -> XCUIApplication {
    let app = XCUIApplication()
    // The message normally stays for 2 seconds, which can pass between two looks of the test.
    app.launchArguments += ["-seedSamplePhotos", "-fakePhotoAccess", "full", "-savedMessageSeconds", "6"]
    app.launch()
    return app
  }

  /// Allows the system's "add photos" question if it comes up.
  private func allowPhotoAdditions() {
    addUIInterruptionMonitor(withDescription: "Photos add permission") { alert in
      for title in ["Allow", "Allow Full Access", "OK"] where alert.buttons[title].exists {
        alert.buttons[title].tap()
        return true
      }
      return false
    }
  }

  /// Save ──► Home with the same photos, and "Saved to Photos".
  @MainActor
  func testSaveReturnsToHomeAndConfirms() throws {
    allowPhotoAdditions()
    let app = launchWithSamplePhotos()
    XCTAssertTrue(app.buttons["Generate Final Take"].waitForExistence(timeout: 10))
    app.buttons["Generate Final Take"].tap()
    XCTAssertTrue(app.staticTexts["The Final Take"].waitForExistence(timeout: generationTimeout))

    app.buttons["Save to Photos"].tap()
    // Interacting with the app lets the interruption monitor answer the permission question.
    let confirmation = app.staticTexts["Saved to Photos"]
    if !confirmation.waitForExistence(timeout: 20) { app.tap() }

    XCTAssertTrue(confirmation.waitForExistence(timeout: 20), "The app did not confirm the save.")
    XCTAssertTrue(app.staticTexts["Selected Photos"].exists, "Save must return to Home.")
    XCTAssertFalse(app.staticTexts["The Final Take"].exists)
    XCTAssertEqual(app.buttons.matching(identifier: "Remove photo").count, 6)
    XCTAssertTrue(confirmation.waitForNonExistence(timeout: 10), "The confirmation must disappear by itself.")
  }
}
