import XCTest

/// Where the overview leads: with no
/// accounts, the Bank screen, where banks
/// are linked; from Recent activity, every
/// transaction.
final class OverviewTests: XCTestCase {
  @MainActor
  func testEmptyOpensBank() {
    let app = App.start(
      screen: .overviewEmpty
    )
    let open = app.button("Open Bank")
    XCTAssertTrue(open.appears())
    open.tap()
    XCTAssertTrue(app.bar("Bank").appears())
  }

  /// Recent activity opens every
  /// transaction.
  @MainActor
  func testRecentOpensTransactions() {
    let app = App.start(
      screen: .overviewActivity
    )
    let all = app.button("All transactions")
    XCTAssertTrue(all.appears())
    all.tap()
    XCTAssertTrue(
      app.bar("Transactions").appears()
    )
  }
}
