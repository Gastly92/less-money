import XCTest

/// The tabs, a period and a total on the
/// Spending screen, and choosing how a
/// transaction counts.
final class SpendingTests: XCTestCase {
  @MainActor
  func testTabs() {
    let app = App.show(.main)
    let tabs = app.tabBars.buttons
    XCTAssertTrue(
      app.bar("Overview").appears()
    )
    for name in [
      "Spending", "Recurring",
      "Transactions", "Settings",
      "Overview",
    ] {
      tabs[name].tap()
      XCTAssertTrue(app.bar(name).appears())
    }
  }

  /// A tap on a bar shows that period, and
  /// one on a total lists its transactions.
  @MainActor
  func testPeriodAndTotal() {
    let app = App.show(.spending)
    let bars = app.buttons.matching(
      identifier: "date"
    )
    let older = bars.element(boundBy: 3)
    XCTAssertTrue(older.appears())
    XCTAssertFalse(older.isSelected)
    let name = older.label
    older.tap()
    XCTAssertTrue(app.text(name).appears())
    XCTAssertTrue(older.isSelected)
    // Another span starts at its latest.
    app.button("Year").tap()
    let latest = bars.element(boundBy: 5)
    XCTAssertTrue(
      app.text(latest.label).appears()
    )
    XCTAssertTrue(latest.isSelected)
    app.row("Total spend").tap()
    XCTAssertTrue(
      app.bar("Transactions").appears()
    )
  }

  /// The choice named `name` in the open
  /// transaction's list: its last element
  /// with that name.
  @MainActor
  private func choice(
    _ name: String,
    in app: App
  ) -> XCUIElement {
    let named = app.descendants(
      matching: .any
    )
    .matching(
      NSPredicate(
        format: "label == %@", name
      )
    )
    XCTAssertTrue(
      named.firstMatch.appears()
    )
    return named.element(
      boundBy: named.count - 1
    )
  }

  /// Ignored takes a transaction off the
  /// list of spending, and Automatic
  /// chosen after it keeps it there.
  @MainActor
  func testCountAsAndUndo() {
    let app = App.show(.transactionsCounted)
    let row = app.row("84.20")
    let back = app.navigationBars.buttons
      .firstMatch
    XCTAssertTrue(row.appears())
    row.tap()
    choice("Ignored", in: app).tap()
    choice("Automatic", in: app).tap()
    back.tap()
    XCTAssertTrue(row.appears())
    row.tap()
    choice("Ignored", in: app).tap()
    XCTAssertTrue(
      app.bar("Transaction").exists
    )
    back.tap()
    XCTAssertTrue(
      app.bar("Transactions").appears()
    )
    XCTAssertTrue(
      row.waitForNonExistence(timeout: 5)
    )
  }

  /// Try again saves the choice that
  /// couldn't be, and the warning goes.
  @MainActor
  func testTryAgainSavesChoice() {
    let app = App.show(.entryUnsaved)
    let again = app.button("Try again")
    XCTAssertTrue(again.appears())
    again.tap()
    XCTAssertTrue(
      again.waitForNonExistence(timeout: 5)
    )
  }

  /// Income opens to its transactions, with
  /// a check Plaid doesn't place, one of
  /// those to itself, and Back returns
  /// through each.
  @MainActor
  func testIncomeOpensItsOwn() {
    let app = App.show(.spending)
    let total = app.row("Income")
    XCTAssertTrue(total.appears())
    total.tap()
    XCTAssertTrue(
      app.bar("Transactions").appears()
    )
    // Past the filters.
    app.swipeUp()
    XCTAssertTrue(
      app.row("Check Deposit").appears()
    )
    XCTAssertFalse(app.row("Wire").exists)
    app.row("Check Deposit").tap()
    let one = app.bar("Transaction")
    XCTAssertTrue(one.appears())
    XCTAssertTrue(
      app.text("Plaid's category").appears()
    )
    let back = app.navigationBars.buttons
      .firstMatch
    back.tap()
    XCTAssertTrue(
      app.bar("Transactions").appears()
    )
    XCTAssertTrue(
      app.row("Check Deposit").appears()
    )
    back.tap()
    XCTAssertTrue(
      app.bar("Spending").appears()
    )
  }
}
