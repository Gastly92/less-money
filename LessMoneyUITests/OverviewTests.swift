import XCTest

/// The empty overview offers sample
/// accounts, and shows them once asked.
final class OverviewTests: XCTestCase {
  @MainActor
  func testSampleAccounts() {
    let app = App.start(
      screen: .overviewEmpty
    )
    let bar = app.bar("Overview")
    XCTAssertTrue(bar.appears())
    let show = app.button(
      "Show sample accounts"
    )
    XCTAssertTrue(show.appears())
    show.tap()
    let checking = app.text(
      "Everyday Checking"
    )
    XCTAssertTrue(checking.appears())
  }
}
