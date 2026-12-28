import XCTest

/// Where the overview leads: with no
/// accounts, the Bank screen, where banks
/// are linked; from a kind's row, its
/// accounts; from Recent activity, every
/// transaction.
final class OverviewTests: XCTestCase {
  /// A tap on a kind opens it to its
  /// accounts, and another closes it.
  /// Savings, as Recent activity names
  /// the checking account and the card.
  @MainActor
  func testKindOpensToItsAccounts() {
    let app = App.show(.overview)
    let kind = app.button("savings")
    let account = app.text("Plaid Saving")
    XCTAssertTrue(kind.appears())
    XCTAssertFalse(account.exists)
    kind.tap()
    XCTAssertTrue(account.appears())
    XCTAssertFalse(
      app.text("Plaid IRA").exists
    )
    kind.tap()
    XCTAssertTrue(
      account.waitForNonExistence(timeout: 5)
    )
  }

  @MainActor
  func testEmptyOpensBank() {
    let app = App.show(.overviewEmpty)
    let open = app.button("Open Bank")
    XCTAssertTrue(open.appears())
    open.tap()
    XCTAssertTrue(app.bar("Bank").appears())
  }

  /// Pulling down refreshes. With no
  /// backend in tests the screen says
  /// it couldn't, as it already does
  /// after the sync on opening, so
  /// what proves the pull ran is the
  /// coverage gate: only this drag
  /// runs the pull's line.
  @MainActor
  func testPullingDownRefreshes() {
    let app = App.show(.overviewAsking)
    let list = app.collectionViews
      .firstMatch
    XCTAssertTrue(list.appears())
    let top = list.coordinate(
      withNormalizedOffset:
        CGVector(dx: 0.5, dy: 0.3)
    )
    let low = list.coordinate(
      withNormalizedOffset:
        CGVector(dx: 0.5, dy: 0.9)
    )
    top.press(
      forDuration: 0.1, thenDragTo: low
    )
    // The notice is a link to Bank, so
    // its text is a button's label.
    let failed = app
      .descendants(matching: .any)
      .matching(
        NSPredicate(
          format: "label CONTAINS %@",
          "Couldn't refresh."
        )
      )
      .firstMatch
    XCTAssertTrue(failed.appears())
  }

  /// Recent activity opens every
  /// transaction.
  @MainActor
  func testRecentOpensTransactions() {
    let app = App.show(.overviewActivity)
    let all = app.button("All transactions")
    XCTAssertTrue(all.appears())
    all.tap()
    XCTAssertTrue(
      app.bar("Transactions").appears()
    )
  }
}
