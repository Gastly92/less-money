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

  private func listed(
    _ entries: [Entry],
    account: Account? = nil,
    period: Ledger.Period = .all
  ) -> [String] {
    Ledger(
      entries: entries,
      account: account,
      period: period,
      now: now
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
      listed(all, account: two),
      ["b3", "b100"]
    )
  }

  func testPeriodsReachBack() throws {
    let one = try account(
      "a", days: [0, 7, 8, 30, 31, 90, 91]
    )
    let all = entries(of: [one])
    XCTAssertEqual(
      listed(all, period: .week),
      ["a0", "a7"]
    )
    XCTAssertEqual(
      listed(all, period: .month),
      ["a0", "a7", "a8", "a30"]
    )
    XCTAssertEqual(
      listed(all, period: .quarter).count, 6
    )
    XCTAssertEqual(listed(all).count, 7)
    XCTAssertEqual(
      Ledger.Period.allCases.map(\.title),
      [
        "All time", "Last 7 days",
        "Last 30 days", "Last 90 days",
      ]
    )
  }

  /// With nothing stored it says to link
  /// a bank; with nothing matching, to
  /// change the filters.
  func testNoteSaysWhyNoneShow() throws {
    let none = Ledger(
      entries: [],
      account: nil,
      period: .all,
      now: now
    )
    XCTAssertTrue(
      none.note.contains("Link a bank")
    )
    let one = try account("a", days: [40])
    let old = Ledger(
      entries: entries(of: [one]),
      account: nil,
      period: .week,
      now: now
    )
    XCTAssertTrue(old.entries.isEmpty)
    XCTAssertTrue(
      old.note.contains("Try another")
    )
  }
}
