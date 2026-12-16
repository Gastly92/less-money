@testable import LessMoney
import SwiftData
import XCTest

/// Storing sync pages: additions, changes,
/// removals, repeated pages and pending to
/// posted.
@MainActor
final class SyncingTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  var store: ModelContainer?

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
}
