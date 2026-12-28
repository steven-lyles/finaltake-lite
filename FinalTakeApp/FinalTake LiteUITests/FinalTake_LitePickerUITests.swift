import XCTest

/// Flowchart: Home ── choose photos ──► Photo picker ── ✓ ──► Home, photos added.
///
/// These use the system photo picker, which shows the Simulator's own library. They need at
/// least 4 photos there (a fresh Simulator has some; or run `xcrun simctl addmedia booted
/// design/sample-images/group/*`). If it has fewer, the tests are skipped.
final class FinalTake_LitePickerUITests: XCTestCase {
  override func setUpWithError() throws {
    continueAfterFailure = false
  }

  /// Photo access is denied so the picker is the only way to add photos, as on a first launch
  /// where the user said no. Pass `withPhotos` to start with the six sample photos.
  @MainActor
  private func launchApp(withPhotos: Bool = false) -> XCUIApplication {
    let app = XCUIApplication()
    if withPhotos { app.launchArguments += ["-seedSamplePhotos"] }
    app.launchArguments += ["-fakePhotoAccess", withPhotos ? "full" : "denied"]
    app.launch()
    return app
  }

  private func pickerPhotos(in app: XCUIApplication) -> XCUIElementQuery {
    app.images.matching(identifier: "PXGGridLayout-Info")
  }

  private func photoCount(in app: XCUIApplication) -> Int {
    app.buttons.matching(identifier: "Remove photo").count
  }

  /// Opens the picker and waits for its photos.
  @MainActor
  private func openPicker(in app: XCUIApplication) throws {
    app.buttons["Choose photos"].tap()
    XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10), "The photo picker did not open.")
    try XCTSkipUnless(pickerPhotos(in: app).element(boundBy: 3).waitForExistence(timeout: 10),
                      "The Simulator's photo library has fewer than 4 photos.")
  }

  @MainActor
  private func pickPhotos(_ count: Int, in app: XCUIApplication) {
    for index in 0..<count { pickerPhotos(in: app).element(boundBy: index).tap() }
  }

  private func waitForPhotoCount(_ expected: Int, in app: XCUIApplication) {
    let predicate = NSPredicate { _, _ in self.photoCount(in: app) == expected }
    let result = XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)], timeout: 15)
    XCTAssertEqual(result, .completed, "Expected \(expected) photos on Home, found \(photoCount(in: app)).")
  }

  @MainActor
  func testPickedPhotosAppearOnHome() throws {
    let app = launchApp()
    XCTAssertEqual(photoCount(in: app), 0)
    try openPicker(in: app)
    pickPhotos(2, in: app)
    app.buttons["Done"].tap()

    waitForPhotoCount(2, in: app)
    XCTAssertFalse(app.staticTexts["Add at least 2 photos"].exists)
    XCTAssertTrue(app.buttons["Generate Final Take"].isEnabled)
    XCTAssertFalse(app.buttons["Cancel"].exists, "The picker should be closed.")
  }

  @MainActor
  func testCancellingThePickerAddsNothing() throws {
    let app = launchApp()
    try openPicker(in: app)
    pickPhotos(2, in: app)
    app.buttons["Cancel"].tap()

    XCTAssertTrue(app.buttons["Choose photos"].waitForExistence(timeout: 10))
    XCTAssertEqual(photoCount(in: app), 0)
    XCTAssertTrue(app.staticTexts["Add at least 2 photos"].exists)
  }

  @MainActor
  func testPickerAddsToThePhotosAlreadyOnHome() throws {
    let app = launchApp(withPhotos: true)
    XCTAssertEqual(photoCount(in: app), 6)
    try openPicker(in: app)
    pickPhotos(2, in: app)
    app.buttons["Done"].tap()
    waitForPhotoCount(8, in: app)
  }

  @MainActor
  func testPickerAlwaysOpensWithNothingSelected() throws {
    let app = launchApp()
    try openPicker(in: app)
    pickPhotos(2, in: app)
    app.buttons["Done"].tap()
    waitForPhotoCount(2, in: app)

    app.buttons["Choose photos"].tap()
    XCTAssertTrue(app.buttons["Cancel"].waitForExistence(timeout: 10))
    XCTAssertTrue(pickerPhotos(in: app).element(boundBy: 0).waitForExistence(timeout: 10))
    XCTAssertFalse(app.buttons["Done"].isEnabled, "Nothing should be selected when the picker opens.")
  }

  @MainActor
  func testFillingTheSetClosesChoosePhotosAndShowsTheLimitHint() throws {
    let app = launchApp(withPhotos: true)
    try openPicker(in: app)
    pickPhotos(4, in: app)
    app.buttons["Done"].tap()
    waitForPhotoCount(10, in: app)

    XCTAssertFalse(app.buttons["Choose photos"].isEnabled)
    XCTAssertTrue(app.staticTexts["10 photos is the limit. Remove one to add another."].exists)

    app.buttons.matching(identifier: "Remove photo").element(boundBy: 0).tap()
    XCTAssertTrue(app.buttons["Choose photos"].isEnabled)
    XCTAssertFalse(app.staticTexts["10 photos is the limit. Remove one to add another."].exists)
  }
}
