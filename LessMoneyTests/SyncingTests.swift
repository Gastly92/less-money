@testable import LessMoney
import SwiftData
import XCTest

/// Storing sync pages: additions, changes,
/// removals, repeated pages, pending to
/// posted, banks that fail or go, and
/// replies that can't be read.
@MainActor
final class SyncingTests: XCTestCase {
  private typealias Pages = SyncPages

  private let now = TestScreens.now
  private var store: ModelContainer?

  private var utc: Calendar {
    var calendar = Calendar(
      identifier: .gregorian
    )
    calendar.timeZone = .gmt
    return calendar
  }

  private func context() throws
    -> ModelContext {
    let opened = try AppStore.open(
      inMemory: true
    )
    store = opened
    return opened.mainContext
  }

  @discardableResult
  private func apply(
    _ pages: [[String: Any]],
    in context: ModelContext
  ) throws -> Syncing.Round {
    try Syncing.apply(
      Pages.reply(pages),
      in: context,
      now: now,
      calendar: utc
    )
  }

  private func accounts(
    _ context: ModelContext
  ) throws -> [Account] {
    try context.fetch(
      FetchDescriptor<Account>(
        sortBy: [SortDescriptor(\.sourceID)]
      )
    )
  }

  private func entries(
    _ context: ModelContext
  ) throws -> [Entry] {
    try context.fetch(
      FetchDescriptor<Entry>(
        sortBy: [SortDescriptor(\.sourceID)]
      )
    )
  }

  private func bank(
    _ context: ModelContext
  ) throws -> Bank {
    try XCTUnwrap(
      context.fetch(
        FetchDescriptor<Bank>()
      ).first
    )
  }

  /// A first page, with an account that
  /// has no balance or currency.
  @discardableResult
  private func firstPage(
    _ context: ModelContext
  ) throws -> Syncing.Round {
    try apply(
      [
        Pages.page(
          accounts: [
            Pages.account("a0"),
            Pages.account(
              "a1",
              kind: "loan",
              balance: nil,
              currency: nil
            ),
          ],
          added: [
            Pages.entry("t0"),
            Pages.entry(
              "t1",
              account: "a1",
              currency: nil
            ),
          ],
          cursor: "c1",
          more: true
        ),
      ],
      in: context
    )
  }

  /// A first page stores the bank and its
  /// accounts, and the cursor with them.
  func testFirstPageStoresAccounts()
    throws {
    let context = try context()
    let round = try firstPage(context)
    XCTAssertEqual(
      round,
      Syncing.Round(more: true)
    )
    let found = try accounts(context)
    XCTAssertEqual(
      found.map(\.name),
      ["Account a0", "Account a1"]
    )
    XCTAssertEqual(
      found.map(\.kind), [.checking, .loan]
    )
    XCTAssertEqual(
      found.map(\.source), [.plaid, .plaid]
    )
    XCTAssertEqual(
      found.first?.balance,
      Decimal(string: "100.50")
    )
    XCTAssertNil(found.last?.balance)
    // No currency: the default stays.
    XCTAssertEqual(
      found.last?.currency, "USD"
    )
    XCTAssertEqual(
      found.map(\.bankID), ["i0", "i0"]
    )
    XCTAssertEqual(
      found.first?.asOf, now
    )
    let bank = try bank(context)
    XCTAssertEqual(bank.itemID, "i0")
    XCTAssertEqual(bank.cursor, "c1")
    // Mid-run: the run began with none.
    XCTAssertTrue(bank.roundStart.isEmpty)
    XCTAssertEqual(
      try Syncing.cursors(in: context),
      ["i0": "c1"]
    )
  }

  /// A first page's transactions, with
  /// exact amounts.
  func testFirstPageStoresEntries()
    throws {
    let context = try context()
    try firstPage(context)
    let spent = try entries(context)
    XCTAssertEqual(
      spent.map(\.amount),
      [
        Decimal(string: "-12.50"),
        Decimal(string: "-12.50"),
      ]
    )
    XCTAssertEqual(
      spent.map { $0.account?.sourceID },
      ["a0", "a1"]
    )
    XCTAssertEqual(
      spent.first?.payee, "Payee t0"
    )
    // Noon of the day given.
    XCTAssertEqual(
      spent.first?.date,
      Date(
        timeIntervalSince1970: 1_768_392_000
      )
    )
  }

  /// The same page twice adds nothing
  /// twice.
  func testRepeatedPageChangesNothing()
    throws {
    let context = try context()
    let page = Pages.page(
      accounts: [Pages.account("a0")],
      added: [Pages.entry("t0")]
    )
    try apply([page], in: context)
    try apply([page], in: context)
    XCTAssertEqual(
      try accounts(context).count, 1
    )
    XCTAssertEqual(
      try entries(context).count, 1
    )
    let bank = try bank(context)
    XCTAssertEqual(bank.roundStart, "c1")
  }

  /// A new balance, a changed amount, and
  /// a posted transaction for a pending
  /// one.
  private var changes: [String: Any] {
    Pages.page(
      accounts: [
        Pages.account(
          "a0", balance: "7.00"
        ),
      ],
      added: [
        Pages.entry("t1", replaces: "p0"),
      ],
      modified: [
        Pages.entry("t0", amount: "3.25"),
      ],
      cursor: "c2"
    )
  }

  /// Changes replace what's stored; a
  /// posted transaction replaces its
  /// pending one; removals go.
  func testChangesAndRemovals() throws {
    let context = try context()
    try apply(
      [
        Pages.page(
          accounts: [Pages.account("a0")],
          added: [
            Pages.entry("t0"),
            Pages.entry("p0", pending: true),
          ]
        ),
      ],
      in: context
    )
    try apply([changes], in: context)
    var spent = try entries(context)
    XCTAssertEqual(
      spent.map(\.sourceID), ["t0", "t1"]
    )
    XCTAssertEqual(
      spent.first?.amount,
      Decimal(string: "3.25")
    )
    XCTAssertEqual(
      try accounts(context).first?.balance,
      7
    )
    try apply(
      [
        Pages.page(
          removed: ["t0", "never"],
          cursor: "c3"
        ),
      ],
      in: context
    )
    spent = try entries(context)
    XCTAssertEqual(
      spent.map(\.sourceID), ["t1"]
    )
    XCTAssertEqual(
      try bank(context).cursor, "c3"
    )
  }

  /// A transaction on an account the bank
  /// didn't list is left out.
  func testUnknownAccountIsSkipped() throws {
    let context = try context()
    try apply(
      [
        Pages.page(
          added: [
            Pages.entry("t0", account: "zz"),
          ]
        ),
      ],
      in: context
    )
    XCTAssertTrue(
      try entries(context).isEmpty
    )
  }

  /// A bank the backend no longer lists
  /// goes with its accounts and
  /// transactions; sample accounts stay,
  /// even with the same IDs.
  func testRemovedBankGoes() throws {
    let context = try context()
    SeedData.insert(
      into: context, now: now, .card
    )
    try apply(
      [
        Pages.page(
          "i0",
          accounts: [Pages.account("a0")],
          added: [Pages.entry("c0")]
        ),
        Pages.page(
          "i1",
          accounts: [Pages.account("a1")],
          added: [
            Pages.entry("t1", account: "a1"),
          ]
        ),
      ],
      in: context
    )
    try apply(
      [Pages.page("i1")], in: context
    )
    let left = try accounts(context)
    XCTAssertEqual(
      left.map(\.sourceID).sorted(),
      ["", "a1"]
    )
    XCTAssertEqual(
      try entries(context).map(\.sourceID),
      ["c0", "c1", "c2", "t1"]
    )
    let banks = try context.fetch(
      FetchDescriptor<Bank>()
    )
    XCTAssertEqual(
      banks.map(\.itemID), ["i1"]
    )
  }

  /// Errors: a sign-in flags the bank (a
  /// page that works clears it), a restart
  /// starts the run again, and an
  /// unreachable bank is noted.
  func testBankErrors() throws {
    let context = try context()
    try apply(
      [Pages.page(cursor: "c1", more: true)],
      in: context
    )
    try apply(
      [Pages.page(cursor: "c2", more: true)],
      in: context
    )
    var round = try apply(
      [Pages.failed("i0", "restart")],
      in: context
    )
    XCTAssertEqual(
      round, Syncing.Round(more: true)
    )
    XCTAssertTrue(
      try bank(context).cursor.isEmpty
    )
    round = try apply(
      [Pages.failed("i0", "reconnect")],
      in: context
    )
    XCTAssertEqual(round, Syncing.Round())
    XCTAssertTrue(
      try bank(context).needsSignIn
    )
    round = try apply(
      [Pages.failed("i0", "unavailable")],
      in: context
    )
    XCTAssertEqual(
      round, Syncing.Round(missed: true)
    )
    XCTAssertTrue(
      try bank(context).needsSignIn
    )
    try apply([Pages.page()], in: context)
    XCTAssertFalse(
      try bank(context).needsSignIn
    )
  }
}
