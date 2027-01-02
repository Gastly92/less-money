@testable import LessMoney
import SwiftData
import XCTest

/// An account's nickname: what shows,
/// saving it, and what a sync keeps.
@MainActor
final class NicknameTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  /// A bank's account "a0", stored.
  private func account(
    _ context: ModelContext
  ) throws -> Account {
    try apply(
      [
        Pages.page(
          accounts: [Pages.account("a0")]
        ),
      ],
      in: context
    )
    return try XCTUnwrap(
      accounts(context).first
    )
  }

  func testNicknameShowsOverTheName()
    throws {
    let account = try account(context())
    XCTAssertNil(account.alias)
    XCTAssertEqual(
      account.title, "Account a0"
    )
    XCTAssertNil(account.given)
    account.nickname = "Bills"
    XCTAssertEqual(account.alias, "Bills")
    XCTAssertEqual(account.title, "Bills")
    XCTAssertEqual(
      account.given, "Account a0"
    )
  }

  /// Saved without the spaces around it;
  /// only spaces clear it.
  func testRenameSaves() throws {
    let context = try context()
    let account = try account(context)
    for (typed, kept) in [
      " Bills \n": "Bills", "  ": "",
    ] {
      let saved = account.rename(
        to: typed
      ) {
        try context.save()
      }
      XCTAssertTrue(saved)
      XCTAssertEqual(account.nickname, kept)
      XCTAssertFalse(context.hasChanges)
    }
  }

  /// A failed save puts back the old
  /// nickname and keeps others' unsaved
  /// changes.
  func testFailureRestoresNickname()
    throws {
    let context = try context()
    let account = try account(context)
    account.nickname = "Bills"
    account.balance = 7
    let saved = account.rename(to: "Fun") {
      throw CocoaError(.fileWriteOutOfSpace)
    }
    XCTAssertFalse(saved)
    XCTAssertEqual(account.nickname, "Bills")
    XCTAssertEqual(account.balance, 7)
  }

  /// A sync changes the bank's name and
  /// leaves the nickname.
  func testSyncKeepsNickname() throws {
    let context = try context()
    let account = try account(context)
    account.nickname = "Bills"
    var renamed = Pages.account("a0")
    renamed["name"] = "New name"
    try apply(
      [Pages.page(accounts: [renamed])],
      in: context
    )
    XCTAssertEqual(account.name, "New name")
    XCTAssertEqual(account.title, "Bills")
  }

  /// By what shows, numbers in order;
  /// the same title goes by ID.
  func testSortsByTitle() {
    let made = [
      ("b", "Card 10", ""),
      ("a", "Zeta", "card 2"),
      ("d", "Same", ""),
      ("c", "Same", ""),
    ]
    .map { id, name, nickname in
      let account = Account(
        name: name,
        kind: .credit,
        balance: nil,
        asOf: nil
      )
      account.sourceID = id
      account.nickname = nickname
      return account
    }
    XCTAssertEqual(
      Account.byTitle(made)
        .map(\.sourceID),
      ["a", "b", "c", "d"]
    )
  }

  /// A bank that wants its sign-in names
  /// its accounts as the user does.
  func testSignInUsesNicknames() throws {
    let context = try context()
    let account = try account(context)
    account.nickname = "Bills"
    let bank = try bank(context)
    bank.needsSignIn = true
    let status = BankStatus(
      banks: [bank],
      accounts: [account],
      result: "done"
    )
    XCTAssertEqual(status.signIn, ["Bills"])
  }

  /// The sample with a nickname has it on
  /// the card alone.
  func testSampleNicknamesTheCard() throws {
    let context = try context()
    SeedData.insert(
      into: context, now: now, .named
    )
    let named = try accounts(context)
      .filter { $0.alias != nil }
    XCTAssertEqual(
      named.map(\.sourceID), ["card"]
    )
    XCTAssertEqual(
      named.first?.title,
      SeedData.cardName
    )
  }
}
