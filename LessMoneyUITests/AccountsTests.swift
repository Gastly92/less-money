import XCTest

/// The accounts' nicknames: reached from
/// Settings, and shown as typed.
final class AccountsTests: XCTestCase {
  @MainActor
  func testSettingsOpensAccounts() {
    let app = App.show(.settings)
    let link = app.button("Accounts")
    XCTAssertTrue(link.appears())
    link.tap()
    XCTAssertTrue(
      app.bar("Accounts").appears()
    )
  }

  /// A nickname typed for the first
  /// account, checking, shows in place of
  /// the bank's name at once.
  @MainActor
  func testNicknameShowsAsTyped() {
    let app = App.show(.accounts)
    let field = app.textFields["nickname"]
      .firstMatch
    XCTAssertTrue(field.appears())
    field.tap()
    field.typeText("Rainy")
    let title = app.text("Rainy")
    XCTAssertTrue(title.appears())
  }
}
