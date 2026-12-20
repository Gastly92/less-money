@testable import LessMoney
import XCTest

/// The widget's refresh button runs what
/// the app set, and nothing without it.
@MainActor
final class RefreshIntentTests: XCTestCase {
  private var times: [Date] = []

  func testRunsTheAppsRefresh() async {
    RefreshIntent.action = {
      self.times.append($0)
    }
    let before = Date.now
    _ = await RefreshIntent().perform()
    RefreshIntent.action = nil
    XCTAssertEqual(times.count, 1)
    let time = times.first ?? .distantPast
    XCTAssertGreaterThanOrEqual(
      time, before
    )
  }

  func testNothingSetDoesNothing() async {
    RefreshIntent.action = nil
    _ = await RefreshIntent().perform()
    XCTAssertTrue(times.isEmpty)
  }
}
