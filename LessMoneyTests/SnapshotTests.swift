@testable import LessMoney
import XCTest

/// A picture of every screen (`ScreenID`) in
/// each look (see `Looks`), set up by
/// `TestScreens`. `main` and `transactions`
/// (`transactionsAsking` is the same list)
/// have no light picture: iOS draws the
/// glass of the tab bar and the search
/// icon a shade different there now and
/// then, over the 0.01% allowed. Their dark
/// and large ones never varied that much,
/// and keep the look checked.
@MainActor
final class SnapshotTests: XCTestCase {
  func testEveryScreen() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let varying: [ScreenID] = [
      .main, .transactions,
      .transactionsAsking,
    ]
    for screen in ScreenID.allCases {
      let page = try TestScreens.page(screen)
      let name = screen.rawValue
      Looks.check(
        page,
        named: name,
        except: varying.contains(screen)
          ? "light" : nil
      )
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

  /// Nicknames on the widget at its real
  /// width: one that fits follows the
  /// payee, also on a pending row; one
  /// the row has no room for is left
  /// out, and the payee stays whole. At
  /// large text none fits.
  func testNamedWidget() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let now = TestScreens.now
    let sample = WidgetFeed.sample(
      at: now - 3600
    )
    let names = [
      "Card",
      "Everyday",
      "The card I take on every trip abroad",
    ]
    let feed = WidgetFeed(
      isOn: true,
      updated: sample.updated,
      rows: zip(sample.rows, names).map {
        var row = $0
        row.account = $1
        return row
      }
    )
    let widget = FeedView(
      feed: feed, now: now
    )
    .frame(width: 306, height: 126)
    .padding()
    Looks.check(widget, named: "widgetNamed")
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

  /// The spending widget: small, in two
  /// currencies, a day out of date, with
  /// a bank's first transactions from
  /// after the month began, and before
  /// anything was spent.
  func testMonthWidget() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let now = TestScreens.now
    let feed = WidgetFeed
      .sample(at: now - 3600)
    var two = feed
    two.month = WidgetFeed.Month(
      start: now,
      totals: ["EUR", "USD"].map {
        let some = WidgetFeed.Money(
          currency: $0, amount: "18.50"
        )
        return WidgetFeed.Totals(
          income: some, spent: some
        )
      }
    )
    var none = feed
    none.month = WidgetFeed.Month(
      start: now, totals: []
    )
    var partial = feed
    partial.month?.isPartial = true
    let old = WidgetFeed.sample(
      at: now - WidgetFeed.staleAfter - 60
    )
    for (name, shown) in [
      "widgetMonth": feed,
      "widgetMonthTwo": two,
      "widgetMonthNone": none,
      "widgetMonthPartial": partial,
      "widgetMonthStale": old,
    ] {
      let widget = MonthView(
        feed: shown,
        now: now,
        family: .systemSmall
      )
      .frame(width: 130, height: 130)
      .padding()
      Looks.check(widget, named: name)
    }
  }

  /// The medium one, with as many lines as
  /// fit in its real size.
  func testMediumMonthWidget() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let now = TestScreens.now
    let widget = MonthView(
      feed: .sample(at: now - 3600),
      now: now
    )
    .frame(width: 306, height: 126)
    .padding()
    Looks.check(
      widget, named: "widgetMonthMedium"
    )
  }
}
