import XCTest

/// The Transactions screen's search.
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
}
