@testable import LessMoney
import SwiftData
import XCTest

/// The sums the app saves for its widgets.
@MainActor
final class WidgetSumsTests: XCTestCase,
  SpendingTesting {
  private func feed(
    _ entries: [Entry],
    isOn: Bool = true,
    hides: Bool = false
  ) -> WidgetFeed {
    .make(
      from: entries,
      isOn: isOn,
      hidesDetails: hides,
      now: now,
      accounts: [
        account(.checking, 100),
        account(.credit, 140),
        account(.savings, 999),
        account(
          .checking, 50, isClosed: true
        ),
      ]
    )
  }

  private func account(
    _ kind: AccountKind,
    _ balance: Decimal,
    isClosed: Bool = false
  ) -> Account {
    let made = Account(
      name: "A",
      kind: kind,
      balance: balance,
      asOf: nil
    )
    made.isClosed = isClosed
    return made
  }

  /// This month's income and spending, and
  /// the last one's, as the Spending screen
  /// counts them; a currency with nothing
  /// in either month is left out.
  func testMonth() throws {
    let euros = row(
      "t5",
      "-4",
      "25-10-30",
      "TRAVEL",
      "EUR"
    )
    let found = try synced([
      row("t0", "-20", "26-01-02", "TRAVEL"),
      row("t1", "5", "26-01-03", "TRAVEL"),
      row("t2", "90", "26-01-04", "INCOME"),
      row("t3", "-7", "25-12-31", "TRAVEL"),
      row("t4", "-3", "25-11-30", "TRAVEL"),
      euros,
    ])
    let month = WidgetFeed.month(
      of: found, at: now, calendar: utc
    )
    XCTAssertEqual(
      month.totals.map(\.id), ["USD"]
    )
    let sums = month.totals.flatMap {
      [$0.spent, $0.income, $0.before]
    }
    XCTAssertEqual(
      sums.map(\.value), [15, 90, 7]
    )
    XCTAssertEqual(
      month.start,
      utc.dateInterval(of: .month, for: now)?
        .start
    )
  }

  /// Net cash is the overview's: open
  /// checking less cards.
  func testNetCash() {
    XCTAssertEqual(
      feed([]).cash?.map(\.value), [-40]
    )
  }

  /// Off, or with details hidden, no sum is
  /// saved.
  func testHiddenSumsStayOut() throws {
    let found = try synced([
      row("t0", "-20", "26-01-02", "TRAVEL"),
    ])
    XCTAssertNotNil(feed(found).month)
    for made in [
      feed(found, isOn: false),
      feed(found, hides: true),
    ] {
      XCTAssertNil(made.cash)
      XCTAssertNil(made.month)
    }
  }

  /// How a refresh went leaves the sums as
  /// they are, and they're read back as
  /// saved.
  func testKeptThroughMarks() throws {
    let made = feed([]).after(
      refresh: "failed", good: 0
    )
    XCTAssertEqual(made.cash?.count, 1)
    XCTAssertNotNil(made.month)
    let copy = try JSONDecoder().decode(
      WidgetFeed.self,
      from: JSONEncoder().encode(made)
    )
    XCTAssertEqual(copy, made)
  }

  func testAmounts() {
    let bad = WidgetFeed.Money(
      currency: "USD", amount: "x"
    )
    XCTAssertEqual(bad.value, 0)
  }
}
