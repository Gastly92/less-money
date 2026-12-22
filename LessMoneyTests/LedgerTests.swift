@testable import LessMoney
import SwiftData
import XCTest

/// What the Transactions screen lists.
@MainActor
final class LedgerTests: XCTestCase {
  private let now = TestScreens.now
  private var store: ModelContainer?

  /// An account with one transaction for
  /// each of `days` ago, named for the
  /// account and the day.
  private func account(
    _ name: String,
    days: [Double]
  ) throws -> Account {
    let opened = try store
      ?? AppStore.open(inMemory: true)
    store = opened
    let made = Account(
      name: name,
      kind: .credit,
      balance: 1,
      asOf: nil
    )
    opened.mainContext.insert(made)
    for day in days {
      let entry = Entry(
        sourceID: "\(name)\(Int(day))",
        payee: "\(name)\(Int(day))",
        amount: -1,
        date: now - day * 86_400
      )
      opened.mainContext.insert(entry)
      entry.account = made
    }
    return made
  }

  /// What's listed `hours` from noon,
  /// under a filter `change` sets up.
  private func listed(
    _ entries: [Entry],
    hours: Double = 0,
    _ change: (
      (inout Ledger.Filter) -> Void
    )? = nil
  ) -> [String] {
    var utc = Calendar(
      identifier: .gregorian
    )
    utc.timeZone = .gmt
    var filter = Ledger.Filter(now: now)
    change?(&filter)
    return Ledger(
      entries: entries,
      filter: filter,
      now: now + hours * 3600,
      calendar: utc,
      locale: Locale(identifier: "en_US")
    )
    .entries.map(\.payee)
  }

  private func entries(
    of accounts: [Account]
  ) -> [Entry] {
    accounts.flatMap { $0.entries ?? [] }
  }

  func testNewestFirstAcrossAccounts()
    throws {
    let one = try account(
      "a", days: [0, 40]
    )
    let two = try account(
      "b", days: [3, 100]
    )
    let all = entries(of: [one, two])
    XCTAssertEqual(
      listed(all),
      ["a0", "b3", "a40", "b100"]
    )
    XCTAssertEqual(
      listed(all) { $0.account = two },
      ["b3", "b100"]
    )
  }

  func testPeriodsReachBack() throws {
    let one = try account(
      "a", days: [0, 7, 8, 30, 31, 90, 91]
    )
    let all = entries(of: [one])
    XCTAssertEqual(
      listed(all) { $0.period = .week },
      ["a0", "a7"]
    )
    XCTAssertEqual(
      listed(all) { $0.period = .month },
      ["a0", "a7", "a8", "a30"]
    )
    XCTAssertEqual(
      listed(all) { $0.period = .quarter }
        .count,
      6
    )
    XCTAssertEqual(listed(all).count, 7)
    XCTAssertEqual(
      Ledger.Period.allCases.map(\.title),
      [
        "All time", "Last 7 days",
        "Last 30 days", "Last 90 days",
        "Custom dates",
      ]
    )
  }

  /// A transaction's day is stored as
  /// noon: the day a period reaches back
  /// to is listed in the morning and in
  /// the evening alike, and the day
  /// before it at neither.
  func testBoundaryDayCountsInFull()
    throws {
    let one = try account(
      "a", days: [7, 8]
    )
    let all = entries(of: [one])
    for hours in [-11.0, 0, 11] {
      XCTAssertEqual(
        listed(all, hours: hours) {
          $0.period = .week
        },
        ["a7"]
      )
    }
  }

  /// With nothing stored it says to link
  /// a bank; with nothing matching, to
  /// change the filters.
  func testNoteSaysWhyNoneShow() throws {
    let none = Ledger(
      entries: [],
      filter: Ledger.Filter(now: now),
      now: now
    )
    XCTAssertTrue(
      none.note.contains("Link a bank")
    )
    let one = try account("a", days: [40])
    var week = Ledger.Filter(now: now)
    week.period = .week
    let old = Ledger(
      entries: entries(of: [one]),
      filter: week,
      now: now
    )
    XCTAssertTrue(old.entries.isEmpty)
    XCTAssertTrue(
      old.note.contains("Try another")
    )
  }
}
