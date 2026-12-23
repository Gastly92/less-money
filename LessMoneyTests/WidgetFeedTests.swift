@testable import LessMoney
import SwiftData
import XCTest

/// What the widget shows, and the feed the
/// app saves for it.
@MainActor
final class WidgetFeedTests: XCTestCase {
  private let now = TestScreens.now
  private let day = WidgetFeed.staleAfter

  private func feed(
    isOn: Bool = true,
    rows: [WidgetFeed.Row]? = nil,
    updated: Date? = nil
  ) -> WidgetFeed {
    let sample = WidgetFeed.sample(at: now)
    return WidgetFeed(
      isOn: isOn,
      updated: updated ?? now,
      rows: rows ?? sample.rows
    )
  }

  func testLooks() {
    let look = WidgetFeed.look
    XCTAssertEqual(look(nil, now), .off)
    XCTAssertEqual(
      look(feed(isOn: false), now), .off
    )
    XCTAssertEqual(
      look(feed(rows: []), now), .empty
    )
    XCTAssertEqual(
      look(feed(), now + day),
      .rows(stale: false)
    )
    XCTAssertEqual(
      look(feed(), now + day + 1),
      .rows(stale: true)
    )
  }

  func testRedrawsWhenItGoesStale() {
    let redraws = WidgetFeed.redraws
    XCTAssertEqual(
      redraws(feed(), now),
      [now, now + day + 1]
    )
    let old = feed(updated: now - 2 * day)
    XCTAssertEqual(redraws(old, now), [now])
    XCTAssertEqual(redraws(nil, now), [now])
  }

  func testSampleIsExact() {
    let rows = WidgetFeed.sample(at: now)
      .rows
    XCTAssertEqual(
      rows.count, WidgetFeed.limit
    )
    XCTAssertEqual(
      rows.filter(\.isPending).map(\.id),
      ["0"]
    )
    XCTAssertEqual(
      rows.first?.amount,
      Decimal(-4218) / 100
    )
  }

  /// The widget tries the most rows
  /// first, then one fewer each time,
  /// down to one.
  func testCountsRunFromMostToOne() {
    let sample = WidgetFeed.sample(at: now)
    XCTAssertEqual(
      sample.counts(upTo: 3), [3, 2, 1]
    )
    XCTAssertEqual(
      sample.counts(upTo: WidgetFeed.limit)
        .first,
      16
    )
    let two = WidgetFeed(
      isOn: true,
      updated: now,
      rows: Array(sample.rows.prefix(2))
    )
    XCTAssertEqual(
      two.counts(upTo: 3), [2, 1]
    )
    let none = WidgetFeed(
      isOn: true, updated: now, rows: []
    )
    XCTAssertEqual(none.counts(upTo: 3), [1])
  }

  /// Twenty transactions on a card, an
  /// hour apart, newest last.
  private func entries(
    in store: ModelContainer
  ) throws -> [Entry] {
    let context = store.mainContext
    for hour in 0..<20 {
      context.insert(
        Entry(
          sourceID: "e\(hour)",
          payee: "Shop \(hour)",
          amount: Decimal(-hour),
          date: now + Double(hour) * 3600,
          currency: "EUR",
          isPending: hour == 19
        )
      )
    }
    return try context.fetch(
      FetchDescriptor<Entry>()
    )
  }

  func testFeedKeepsTheNewestFew() throws {
    let store = try AppStore.open(
      inMemory: true
    )
    let all = try entries(in: store)
    let made = WidgetFeed.make(
      from: all,
      isOn: true,
      hidesDetails: false,
      now: now
    )
    XCTAssertEqual(made.updated, now)
    XCTAssertEqual(
      made.rows.map(\.payee),
      (4...19).reversed().map {
        "Shop \($0)"
      }
    )
    let first = try XCTUnwrap(
      made.rows.first
    )
    XCTAssertEqual(first.amount, -19)
    XCTAssertEqual(first.currency, "EUR")
    XCTAssertTrue(first.isPending)
  }

  func testHiddenFeedLeavesDetailsOut()
    throws {
    let store = try AppStore.open(
      inMemory: true
    )
    let all = try entries(in: store)
    let hidden = WidgetFeed.make(
      from: all,
      isOn: true,
      hidesDetails: true,
      now: now
    )
    XCTAssertEqual(
      hidden.rows.count, WidgetFeed.limit
    )
    for row in hidden.rows {
      XCTAssertNil(row.payee)
      XCTAssertNil(row.amountText)
      XCTAssertNil(row.amount)
    }
    let off = WidgetFeed.make(
      from: all,
      isOn: false,
      hidesDetails: false,
      now: now
    )
    XCTAssertFalse(off.isOn)
    XCTAssertTrue(off.rows.isEmpty)
  }

  /// A feed saved before the widget had a
  /// refresh button still opens.
  func testOlderFeedsStillRead() throws {
    let old = """
      {"isOn":true,"updated":0,"rows":[]}
      """
    let read = try JSONDecoder().decode(
      WidgetFeed.self,
      from: Data(old.utf8)
    )
    XCTAssertNil(read.problem)
    XCTAssertTrue(read.isOn)
    let marked = read.after(
      refresh: "refused", good: 0
    )
    XCTAssertEqual(
      marked.problem, .failed
    )
    XCTAssertEqual(
      marked.updated, read.updated
    )
    let copy = try JSONDecoder().decode(
      WidgetFeed.self,
      from: JSONEncoder().encode(marked)
    )
    XCTAssertEqual(copy, marked)
  }

  /// A feed is dated when a refresh last
  /// got everything, with the settings
  /// applied, and says so if the last
  /// one failed or found Plaid still
  /// preparing; with none on record it's
  /// as made.
  func testFailedRefreshMarksTheFeed() {
    let good = now - 3600
    let time =
      good.timeIntervalSinceReferenceDate
    let hidden = WidgetFeed.make(
      from: [],
      isOn: true,
      hidesDetails: true,
      now: now
    )
    let failed = hidden.after(
      refresh: "failed", good: time
    )
    XCTAssertEqual(failed.problem, .failed)
    XCTAssertEqual(failed.updated, good)
    XCTAssertTrue(failed.isOn)
    let pending = hidden.after(
      refresh: "preparing", good: time
    )
    XCTAssertEqual(
      pending.problem, .preparing
    )
    XCTAssertEqual(pending.updated, good)
    let done = hidden.after(
      refresh: "done", good: time
    )
    XCTAssertNil(done.problem)
    XCTAssertEqual(done.updated, good)
    let never = hidden.after(
      refresh: "done", good: 0
    )
    XCTAssertEqual(never, hidden)
    let unlinked = hidden.after(
      refresh: nil, good: time
    )
    XCTAssertEqual(unlinked, hidden)
  }
}
