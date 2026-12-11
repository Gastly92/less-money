@testable import LessMoney
import XCTest

/// A picture of every screen (`ScreenID`) in
/// each look (see `Looks`), set up by
/// `TestScreens`.
@MainActor
final class SnapshotTests: XCTestCase {
  func testEveryScreen() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    for screen in ScreenID.allCases {
      let page = try TestScreens.page(screen)
      let name = screen.rawValue
      Looks.check(page, named: name)
    }
  }

  /// The widget a day after the app last
  /// saved its feed: out of date. (The
  /// widget's other looks show in its
  /// settings' preview.)
  func testStaleWidget() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let now = TestScreens.now
    let old = now - WidgetFeed.staleAfter
      - 3600
    let widget = FeedView(
      feed: .sample(at: old),
      now: now
    )
    .frame(height: 170)
    .padding()
    Looks.check(widget, named: "widgetStale")
  }
}
