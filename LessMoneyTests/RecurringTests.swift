@testable import LessMoney
import XCTest

/// What repeats, how often, and when the
/// next is expected. Today is January 15,
/// 2026.
@MainActor
final class RecurringTests: XCTestCase,
  SyncTesting {
  /// Transactions `days` before today.
  private func made(
    _ days: [Int],
    _ payee: String = "Gym",
    _ amount: Decimal = -10,
    currency: String = "USD"
  ) -> [Entry] {
    days.map {
      Entry(
        sourceID: "\(payee) \($0)",
        payee: payee,
        amount: amount,
        date: day(-$0),
        currency: currency
      )
    }
  }

  /// The day `count` after today.
  private func day(_ count: Int) -> Date {
    utc.startOfDay(for: now)
      + Double(count) * 86_400
  }

  private func found(
    _ entries: [Entry]
  ) -> Recurring {
    Recurring(
      entries: entries,
      now: now,
      calendar: utc
    )
  }

  /// What came `days` ago is `cadence`,
  /// next expected `next` days on.
  private func check(
    _ cadence: Recurring.Cadence,
    _ name: String,
    _ days: [Int],
    next: Int
  ) {
    let item = found(made(days)).active
      .first
    XCTAssertEqual(item?.cadence, cadence)
    XCTAssertEqual(
      item?.last, day(-days[0]), name
    )
    XCTAssertEqual(
      item?.next, day(next), name
    )
    XCTAssertEqual(cadence.title, name)
  }

  func testCadences() {
    check(
      .weekly, "Weekly", [1, 8, 16], next: 6
    )
    check(
      .biweekly,
      "Every 2 weeks",
      [2, 16, 29],
      next: 12
    )
    // January 5 to February 5.
    check(
      .monthly,
      "Monthly",
      [10, 41, 71],
      next: 21
    )
    // December 16 to March 16.
    check(
      .quarterly,
      "Quarterly",
      [30, 121, 213],
      next: 60
    )
    // January 5, 2026 to 2027.
    check(
      .yearly,
      "Yearly",
      [10, 375, 741],
      next: 355
    )
  }

  func testNotRecurring() {
    for days in [
      // Twice, no steady time apart, and
      // three on one day.
      [1, 31],
      [1, 21, 41],
      [1, 31, 41],
      [1, 1, 1],
      // Steady lately, by chance.
      [1, 8, 15, 17, 18, 20],
    ] {
      let all = found(made(days))
      XCTAssertTrue(
        all.active.isEmpty, "\(days)"
      )
      XCTAssertTrue(
        all.stopped.isEmpty, "\(days)"
      )
      XCTAssertTrue(
        all.upcoming.isEmpty, "\(days)"
      )
    }
    let mixed = made([1], "Gym", -10)
      + made([31], "Gym", -11)
      + made([61], "Pool", -10)
      + made([91], currency: "EUR")
      + made([121], "Gym", 10)
    XCTAssertTrue(
      found(mixed).active.isEmpty
    )
  }

  /// Another break long ago, a second one
  /// the same day, or a name in other case
  /// doesn't hide it.
  func testStillRecurring() {
    let all = made([1, 1, 31, 61, 200])
      + made([91], "GYM")
    let items = found(all).active
    XCTAssertEqual(items.count, 1)
    XCTAssertEqual(items.first?.payee, "Gym")
    XCTAssertEqual(
      items.first?.last, day(-1)
    )
  }

  /// The user's Ignored, and moves between
  /// their own accounts.
  func testIgnoredIsLeftOut() {
    let chosen = made([1, 31, 61])
    for entry in chosen {
      entry.choice = .ignored
    }
    let moved = made([1, 31, 61], "Save")
    for entry in moved {
      entry.category = "TRANSFER_OUT"
      entry.detail = "TRANSFER_OUT_SAVINGS"
    }
    XCTAssertTrue(
      found(chosen + moved).active.isEmpty
    )
  }

  /// Late until its days of grace are over,
  /// then stopped. Weekly has four.
  func testLateThenStopped() {
    let late = found(made([11, 18, 25]))
    XCTAssertTrue(late.stopped.isEmpty)
    XCTAssertEqual(
      late.upcoming.map(\.date),
      [-4, 3, 10, 17, 24].map(day)
    )
    XCTAssertEqual(
      late.upcoming.map(\.isLate),
      [true, false, false, false, false]
    )
    let over = found(
      made([40, 47, 54], "Old")
        + made([12, 19, 26])
    )
    XCTAssertTrue(over.active.isEmpty)
    XCTAssertTrue(over.upcoming.isEmpty)
    XCTAssertEqual(
      over.stopped.map(\.payee),
      ["Gym", "Old"]
    )
  }

  /// Every one from today through 30 days
  /// on, soonest first; the same day's go
  /// by name.
  func testUpcoming() {
    let all = made([14, 28, 42], "Pay", 900)
      + made([7, 14, 21], "Bus")
      // Next January 14, then February 14.
      + made([32, 62, 93], "Last")
      + made([30, 61, 91], "Beyond")
    let upcoming = found(all).upcoming
    XCTAssertEqual(
      upcoming.map(\.item.payee).prefix(4),
      ["Last", "Bus", "Pay", "Beyond"]
    )
    XCTAssertEqual(
      upcoming.filter {
        $0.item.payee == "Pay"
      }
      .map(\.date),
      [0, 14, 28].map(day)
    )
    XCTAssertEqual(
      upcoming.last?.date, day(30)
    )
    XCTAssertFalse(
      upcoming.contains { $0.date > day(30) }
    )
    let today = upcoming.first {
      $0.item.payee == "Bus"
    }
    XCTAssertEqual(today?.date, day(0))
    XCTAssertEqual(today?.isLate, false)
  }
}
