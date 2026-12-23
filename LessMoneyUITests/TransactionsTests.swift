import XCTest

/// The Transactions screen's search and
/// custom dates.
final class TransactionsTests: XCTestCase {
  /// Typing part of a name leaves only
  /// the transactions with it.
  @MainActor
  func testSearchNarrowsTheList() {
    let app = App.start(
      screen: .transactions
    )
    let other = app.text("Uber")
    XCTAssertTrue(other.appears())
    let search = app.searchFields["Name"]
    search.tap()
    search.typeText("spark")
    XCTAssertTrue(
      other.waitForNonExistence(timeout: 5)
    )
    XCTAssertTrue(
      app.text("SparkFun").exists
    )
  }

  /// A tap on a custom date opens a
  /// calendar to pick another, and Done
  /// closes it.
  @MainActor
  func testCustomDateOpensACalendar() {
    let app = App.start(
      screen: .transactionsRange
    )
    let from = app.button("fromDate")
    XCTAssertTrue(from.appears())
    from.tap()
    let picker = app.datePickers.firstMatch
    XCTAssertTrue(picker.appears())
    app.button("Done").tap()
    XCTAssertTrue(
      picker.waitForNonExistence(timeout: 5)
    )
  }
}
