import XCTest

/// The widget's settings: reached from the
/// overview, and a sample purchase shows in
/// the preview.
final class WidgetTests: XCTestCase {
  @MainActor
  func testOverviewOpensWidgetSettings() {
    let app = App.start(screen: .overview)
    let link = app.button("Widget")
    XCTAssertTrue(link.appears())
    link.tap()
    let bar = app.bar("Widget")
    XCTAssertTrue(bar.appears())
  }

  @MainActor
  func testSamplePurchaseShowsInPreview() {
    let app = App.start(screen: .widgetOn)
    let add = app.button(
      "Add a sample purchase"
    )
    XCTAssertTrue(add.appears())
    let bakery = app.text("Bakery")
    XCTAssertFalse(bakery.exists)
    add.tap()
    XCTAssertTrue(bakery.appears())
  }
}
