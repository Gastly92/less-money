import XCTest

/// The widget's settings: reached from the
/// overview, and a failed change stays
/// reported.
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

  /// A change that couldn't be applied
  /// stays reported until saving works
  /// (never here: this screen has no
  /// feed file).
  @MainActor
  func testRetryKeepsReportingFailure() {
    let app = App.start(
      screen: .widgetUnsaved
    )
    let retry = app.button("Try again")
    XCTAssertTrue(retry.appears())
    retry.tap()
    XCTAssertTrue(retry.appears())
  }
}
