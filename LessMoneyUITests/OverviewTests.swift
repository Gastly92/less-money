import XCTest

/// With no accounts, the overview opens
/// the Bank screen, where banks are linked.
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
}
