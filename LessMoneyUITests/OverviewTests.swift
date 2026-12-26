import XCTest

/// Where the overview leads: with no
/// accounts, the Bank screen, where banks
/// are linked; from Recent activity, every
/// transaction.
final class OverviewTests: XCTestCase {
  @MainActor
  func testEmptyOpensBank() {
    let app = App.show(.overviewEmpty)
    let open = app.button("Open Bank")
    XCTAssertTrue(open.appears())
    open.tap()
    XCTAssertTrue(app.bar("Bank").appears())
  }

  /// Pulling down refreshes: with no
  /// backend in tests, it says it
  /// couldn't.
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

  /// A refresh that worked without
  /// asking every bank says so here,
  /// where a pull down asks them.
  @MainActor
  func testSaysABankWasNotAsked() {
    let app = App.show(.overviewUnasked)
    let unasked = app
      .descendants(matching: .any)
      .matching(
        NSPredicate(
          format: "label CONTAINS %@",
          "Couldn't ask every bank"
        )
      )
      .firstMatch
    XCTAssertTrue(unasked.appears())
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
