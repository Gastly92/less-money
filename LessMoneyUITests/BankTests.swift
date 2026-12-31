import XCTest

/// The Bank screen: reached from the
/// Settings, a token saved with its address
/// and removed once confirmed, and a
/// refresh that can't reach the backend
/// (UI tests have no network).
final class BankTests: XCTestCase {
  @MainActor
  func testSettingsOpensBank() {
    let app = App.show(.settings)
    let link = app.button("Bank")
    XCTAssertTrue(link.appears())
    link.tap()
    let bar = app.bar("Bank")
    XCTAssertTrue(bar.appears())
  }

  @MainActor
  func testSaveRefreshAndRemoveToken() {
    let app = App.show(.bank)
    let address = app.textFields[
      "Backend address"
    ]
    XCTAssertTrue(address.appears())
    address.tap()
    address.typeText("https://x.example")
    let token = app.secureTextFields[
      "App token"
    ]
    token.tap()
    token.typeText("t0")
    app.button("Save token").tap()
    let failed = app.text(
      "Couldn't refresh. "
        + "Showing what's saved."
    )
    XCTAssertTrue(failed.appears())
    let saved = app.text("App token saved")
    XCTAssertTrue(saved.appears())
    XCTAssertFalse(address.exists)
    let refresh = app.button("refresh")
    XCTAssertTrue(refresh.isEnabled)
    refresh.tap()
    XCTAssertTrue(failed.appears())
    app.button("Remove token").tap()
    let remove = app.button("Remove")
    XCTAssertTrue(remove.appears())
    XCTAssertTrue(saved.exists)
    remove.tap()
    XCTAssertTrue(
      app.button("Save token").appears()
    )
    // The address waits to be paired with
    // a new token.
    XCTAssertEqual(
      address.value as? String,
      "https://x.example"
    )
    XCTAssertFalse(refresh.isEnabled)
  }
}
