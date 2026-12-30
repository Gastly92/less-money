@testable import LessMoney
import XCTest

/// A picture of every screen (`ScreenID`) in
/// each look (see `Looks`), set up by
/// `TestScreens`. Not `main`, the overview
/// (`overviewActivity`) under a tab bar:
/// iOS draws that bar's glass a shade
/// different now and then, over the 0.01%
/// allowed. `SpendingTests` taps its tabs.
@MainActor
final class SnapshotTests: XCTestCase {
  func testEveryScreen() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let pictured = ScreenID.allCases.filter {
      $0 != .main
    }
    for screen in pictured {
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

  /// The widget after a refresh failed,
  /// with transactions and with none, and
  /// after one that found Plaid still
  /// getting a bank's transactions.
  func testFailedWidget() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let now = TestScreens.now
    let feed = WidgetFeed
      .sample(at: now - 3600)
      .after(refresh: "failed", good: 0)
    let empty = WidgetFeed(
      isOn: true,
      updated: now,
      rows: [],
      problem: .failed
    )
    let waiting = WidgetFeed
      .sample(at: now - 3600)
      .after(refresh: "preparing", good: 0)
    for (name, shown) in [
      "widgetFailed": feed,
      "widgetFailedEmpty": empty,
      "widgetPreparing": waiting,
    ] {
      let widget = FeedView(
        feed: shown, now: now
      )
      .frame(height: 170)
      .padding()
      Looks.check(widget, named: name)
    }
  }

  /// The large widget: as many
  /// transactions as fit, where the
  /// medium one shows three.
  func testLargeWidget() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let now = TestScreens.now
    let widget = FeedView(
      feed: .sample(at: now - 3600),
      now: now,
      family: .systemLarge
    )
    .frame(height: 350)
    .padding()
    Looks.check(widget, named: "widgetLarge")
  }
}
