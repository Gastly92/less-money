@testable import LessMoney
import SwiftData
import XCTest

/// What the Spending screen's totals open:
/// the transactions in them, and no others.
@MainActor
final class SpendingFilterTests: XCTestCase,
  SpendingTesting {
  /// A total opens to its own transactions.
  func testFilterMatchesTotal() throws {
    let all = try synced([
      row("a", "-1", "25-12-01", "TRAVEL"),
      row("b", "-2", "25-12-31", "TRAVEL"),
      row("c", "-4", "26-01-01", "TRAVEL"),
      row("d", "8", "25-12-15", "INCOME"),
    ])
    let period = spending(all).periods[1]
    let listed = Ledger(
      entries: all,
      filter: Ledger.Filter(
        period, .spending
      ),
      now: now,
      calendar: utc
    )
    XCTAssertEqual(
      listed.entries.map(\.sourceID),
      ["b", "a"]
    )
    XCTAssertEqual(
      amounts(period.tally.spent), [3]
    )
  }

  /// Each total opens what it counted,
  /// with what Plaid doesn't place: money
  /// in under income, or as a refund on a
  /// card, and money out under spending.
  func testUnplacedMatchesTotal() throws {
    let all = try synced([
      row(
        "a",
        "120",
        "26-01-05",
        nil,
        on: "c0"
      ),
      row("b", "-60", "26-01-05", nil),
      row("e", "50", "26-01-05", nil),
      row("c", "-9", "26-01-05", "TRAVEL"),
      row("d", "4", "26-01-05", "TRAVEL"),
    ])
    let period = spending(all).periods[0]
    func listed(
      _ filter: Ledger.Filter
    ) -> [String] {
      Ledger(
        entries: all,
        filter: filter,
        now: now,
        calendar: utc
      )
      .entries.map(\.sourceID).sorted()
    }
    XCTAssertEqual(
      listed(Ledger.Filter(
        period, .income
      )),
      ["e"]
    )
    XCTAssertEqual(
      listed(Ledger.Filter(
        period, .spending
      )),
      ["a", "b", "c", "d"]
    )
  }
}
