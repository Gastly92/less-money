@testable import LessMoney
import SwiftData
import XCTest

/// Accounts a bank's complete list leaves
/// out are closed: out of the overview's
/// groups and totals and the sign-in list,
/// their transactions kept. A partial list
/// (older backends) closes nothing, other
/// banks' accounts stay open, and an
/// account listed again opens.
@MainActor
final class SyncClosedTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  /// A reply: bank i0 with `open`, and
  /// bank i1 with its one account.
  private func refresh(
    _ open: [String],
    in context: ModelContext,
    complete: Bool = true
  ) throws {
    try apply(
      [
        Pages.page(
          accounts: open.map {
            Pages.account($0)
          },
          added: [
            Pages.entry("t1", account: "a1"),
          ],
          complete: complete
        ),
        Pages.page(
          "i1",
          accounts: [Pages.account("b0")]
        ),
      ],
      in: context
    )
  }

  private func closed(
    _ context: ModelContext
  ) throws -> [Bool] {
    try accounts(context).map(\.isClosed)
  }

  func testMissingAccountCloses() throws {
    let context = try context()
    try refresh(["a0", "a1"], in: context)
    try refresh(
      ["a0"], in: context, complete: false
    )
    XCTAssertEqual(
      try closed(context),
      [false, false, false]
    )
    try refresh(["a0"], in: context)
    XCTAssertEqual(
      try closed(context),
      [false, true, false]
    )
    XCTAssertEqual(
      try entries(context).map(\.sourceID),
      ["t1"]
    )
    try refresh(["a0", "a1"], in: context)
    XCTAssertEqual(
      try closed(context),
      [false, false, false]
    )
  }

  func testClosedLeftOut() throws {
    let context = try context()
    try refresh(["a0", "a1"], in: context)
    try refresh(["a0"], in: context)
    let all = try accounts(context)
    let overview = Overview(accounts: all)
    XCTAssertEqual(
      overview.groups.flatMap(\.accounts)
        .map(\.sourceID),
      ["a0", "b0"]
    )
    XCTAssertEqual(
      overview.totals.first?.assets,
      Decimal(string: "201.00")
    )
    XCTAssertEqual(
      overview.recent.map(\.sourceID),
      ["t1"]
    )
    let banks = try context.fetch(
      FetchDescriptor<Bank>()
    )
    for bank in banks {
      bank.needsSignIn = true
    }
    let status = BankStatus(
      banks: banks,
      accounts: all,
      result: ""
    )
    XCTAssertEqual(
      status.signIn,
      ["Account a0", "Account b0"]
    )
  }
}
