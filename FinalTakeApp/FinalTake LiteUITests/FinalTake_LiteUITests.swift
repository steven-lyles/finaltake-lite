import XCTest

/// Navigation tests for Home: the arrows that need no engine. The photo library is scripted
/// with launch arguments, so these tests don't depend on what is in the Simulator's library.
final class FinalTake_LiteUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  /// Launches the app with a scripted photo library (debug builds only). With `withPhotos`, the
  /// library holds the six sample photos, which auto-load. `access` is full, limited or denied.
  @MainActor
  private func launchApp(withPhotos: Bool, access: String = "full") -> XCUIApplication {
    let app = XCUIApplication()
    if withPhotos { app.launchArguments += ["-seedSamplePhotos"] }
    app.launchArguments += ["-fakePhotoAccess", access]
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

  /// Launch ── denied ──► no-photos screen with the Settings message.
  @MainActor
  func testDeniedAccessShowsTheSettingsMessage() throws {
    let app = launchApp(withPhotos: true, access: "denied")
    XCTAssertTrue(app.staticTexts["Allow photo access to load your latest shots automatically."].exists)
    XCTAssertTrue(app.buttons["Open Settings"].exists)
    XCTAssertTrue(app.staticTexts["Add at least 2 photos"].exists)
    XCTAssertTrue(app.buttons["Choose photos"].isEnabled)
  }

  /// Launch ── limited ──► photos plus a notice that can be dismissed.
  @MainActor
  func testLimitedAccessShowsADismissibleNotice() throws {
    let app = launchApp(withPhotos: true, access: "limited")
    XCTAssertTrue(app.staticTexts["FinalTake can only see the photos you selected."].exists)
    XCTAssertTrue(app.buttons["Choose More"].exists)
    XCTAssertEqual(app.buttons.matching(identifier: "Remove photo").count, 6)

    app.buttons["Dismiss"].tap()
    XCTAssertFalse(app.staticTexts["FinalTake can only see the photos you selected."].exists)
  }

  /// Launch ── full ──► the latest shots are already on Home.
  @MainActor
  func testFullAccessAutoLoadsTheSamplePhotos() throws {
    let app = launchApp(withPhotos: true)
    XCTAssertEqual(app.buttons.matching(identifier: "Remove photo").count, 6)
    XCTAssertFalse(app.staticTexts["FinalTake can only see the photos you selected."].exists)
    XCTAssertFalse(app.buttons["Open Settings"].exists)
  }
}
