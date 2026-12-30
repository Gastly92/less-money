@testable import LessMoney
import SwiftData
import XCTest

/// The Spending screen's periods, totals and
/// bars.
@MainActor
final class SpendingTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  /// A transaction in dollars, on a day
  /// without its century ("26-01-15").
  private func row(
    _ id: String,
    _ amount: String,
    _ day: String,
    _ category: String?,
    _ currency: String = "USD"
  ) -> [String: Any] {
    Pages.entry(
      id,
      amount: amount,
      date: "20" + day,
      currency: currency,
      category: category
    )
  }

  private func synced(
    _ rows: [[String: Any]]
  ) throws -> [Entry] {
    let context = try context()
    try apply(
      [
        Pages.page(
          accounts: [Pages.account("a0")],
          added: rows
        ),
      ],
      in: context
    )
    return try entries(context)
  }

  private func spending(
    _ entries: [Entry],
    _ span: Spending.Span = .month
  ) -> Spending {
    Spending(
      entries: entries,
      span: span,
      now: now,
      calendar: utc
    )
  }

  private func amounts(
    _ sums: [Overview.Sum]
  ) -> [Decimal] {
    sums.map(\.amount)
  }

  /// Refunds lower spending; what isn't
  /// placed is in no total; the last and
  /// first day of a month fall in it.
  func testTotals() throws {
    let made = try spending(synced([
      row("a", "100", "26-01-01", "INCOME"),
      row("b", "-30", "26-01-31", "TRAVEL"),
      row("c", "10", "26-01-02", "TRAVEL"),
      row("d", "7", "26-01-02", nil),
      row("e", "-8", "26-01-02", nil),
      row("f", "-50", "25-12-31", "TRAVEL"),
    ]))
    XCTAssertEqual(made.currencies, ["USD"])
    let month = made.periods[0].tally
    XCTAssertEqual(
      amounts(month.income), [100]
    )
    XCTAssertEqual(
      amounts(month.spent), [20]
    )
    XCTAssertEqual(
      amounts(month.difference), [80]
    )
    XCTAssertEqual(
      amounts(month.unplacedIn), [7]
    )
    XCTAssertEqual(
      amounts(month.unplacedOut), [-8]
    )
    let before = made.periods[1].tally
    XCTAssertEqual(
      amounts(before.spent), [50]
    )
    XCTAssertTrue(before.unplacedIn.isEmpty)
    XCTAssertTrue(before.unplacedOut.isEmpty)
  }

  /// Each currency has its own totals and
  /// bars, by its own largest amount, oldest
  /// first. Refunds past what was spent
  /// draw no bar.
  func testCurrenciesStayApart() throws {
    let made = try spending(synced([
      row("a", "100", "26-01-03", "INCOME"),
      row("b", "-25", "26-01-03", "TRAVEL"),
      row(
        "c",
        "-9",
        "26-01-03",
        "TRAVEL",
        "EUR"
      ),
      row(
        "d",
        "5",
        "25-12-03",
        "TRAVEL",
        "EUR"
      ),
    ]))
    XCTAssertEqual(
      made.currencies, ["EUR", "USD"]
    )
    let month = made.periods[0].tally
    XCTAssertEqual(
      amounts(month.income), [0, 100]
    )
    XCTAssertEqual(
      amounts(month.spent), [9, 25]
    )
    let dollars = made.bars("USD")
    XCTAssertEqual(
      dollars.map(\.id), [5, 4, 3, 2, 1, 0]
    )
    let last = try XCTUnwrap(dollars.last)
    XCTAssertEqual(last.incomeLevel, 1)
    XCTAssertEqual(last.spentLevel, 0.25)
    let euros = made.bars("EUR").suffix(2)
    XCTAssertEqual(
      euros.map(\.spent), [-5, 9]
    )
    XCTAssertEqual(
      euros.map(\.spentLevel), [0, 1]
    )
    XCTAssertEqual(
      made.bars("GBP").map(\.incomeLevel),
      [0, 0, 0, 0, 0, 0]
    )
  }

  /// The day `date` is, as banks write it.
  private func day(_ date: Date) -> String {
    let parts = utc.dateComponents(
      [.year, .month, .day], from: date
    )
    return [
      parts.year, parts.month, parts.day,
    ]
      .map { String($0 ?? 0) }
      .joined(separator: "-")
  }

  /// The current period's start, last day
  /// and bar label, and the start of the
  /// one before, around Thursday, Jan 15,
  /// 2026, in weeks from Sunday.
  private func facts(
    _ span: Spending.Span
  ) -> String {
    var calendar = utc
    calendar.firstWeekday = 1
    let made = Spending(
      entries: [],
      span: span,
      now: now,
      calendar: calendar
    )
    let period = made.periods[0]
    XCTAssertTrue(
      period.name.contains("2026")
    )
    XCTAssertFalse(span.title.isEmpty)
    return [
      day(period.start),
      day(period.last),
      period.label,
      day(made.periods[1].start),
    ]
    .joined(separator: " ")
  }

  func testSpans() {
    XCTAssertEqual(
      facts(.week),
      "2026-1-11 2026-1-17 1/11 2026-1-4"
    )
    XCTAssertEqual(
      facts(.month),
      "2026-1-1 2026-1-31 Jan 2025-12-1"
    )
    XCTAssertEqual(
      facts(.quarter),
      "2026-1-1 2026-3-31 Q1 2025-10-1"
    )
    XCTAssertEqual(
      facts(.year),
      "2026-1-1 2026-12-31 2026 2025-1-1"
    )
  }

  /// A quarter's start, from its last
  /// month.
  func testQuarterFromItsLastMonth() {
    let june = now + 150 * 86_400
    let dates = Spending.Span.quarter.dates(
      back: 0, now: june, calendar: utc
    )
    XCTAssertEqual(
      day(dates.start), "2026-4-1"
    )
    XCTAssertEqual(
      day(dates.end), "2026-7-1"
    )
  }

  /// The current period isn't over, and one
  /// from before a bank's transactions
  /// begin may lack some.
  func testPartialPeriods() throws {
    let made = try spending(synced([
      row("a", "-1", "25-11-20", "TRAVEL"),
    ]))
    XCTAssertEqual(
      made.periods.map(\.notes.count),
      [1, 0, 1, 1, 1, 1]
    )
    XCTAssertEqual(
      made.bars("USD").map(\.isPartial),
      [true, true, true, true, false, true]
    )
  }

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
}
