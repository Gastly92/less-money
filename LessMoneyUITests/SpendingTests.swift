import XCTest

/// The tabs, a period and a total on the
/// Spending screen, and choosing how a
/// transaction counts.
final class SpendingTests: XCTestCase {
  /// The first button whose label starts
  /// with `text`.
  @MainActor
  private func button(
    _ text: String,
    in app: App
  ) -> XCUIElement {
    app.buttons.matching(
      NSPredicate(
        format: "label BEGINSWITH %@", text
      )
    )
    .firstMatch
  }

  @MainActor
  func testTabs() {
    let app = App.show(.main)
    let tabs = app.tabBars.buttons
    XCTAssertTrue(
      app.bar("Overview").appears()
    )
    for name in [
      "Spending", "Transactions", "Overview",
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
    button("Total spend", in: app).tap()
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
    let named = app.staticTexts.matching(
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
    let row = app.buttons.matching(
      NSPredicate(
        format: "label CONTAINS %@", "84.20"
      )
    )
    .firstMatch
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
}
