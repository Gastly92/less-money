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

  /// Two accounts' nicknames typed: one
  /// that can't be saved stays marked,
  /// with its account called what it
  /// was, whatever the other's does.
  func testDraftsFailOnTheirOwn() throws {
    let context = try context()
    try apply(
      [
        Pages.page(
          accounts: [
            Pages.account("a0"),
            Pages.account("a1"),
          ]
        ),
      ],
      in: context
    )
    let both = try accounts(context)
    both[0].nickname = "Bills"
    try context.save()
    var first = NicknameDraft(both[0])
    var second = NicknameDraft(both[1])
    XCTAssertEqual(first.text, "Bills")
    XCTAssertFalse(first.isUnsaved)
    first.text = "Fun"
    first.save(to: both[0]) {
      throw CocoaError(.fileWriteOutOfSpace)
    }
    second.text = "Trips"
    second.save(to: both[1]) {
      try context.save()
    }
    XCTAssertTrue(first.isUnsaved)
    XCTAssertEqual(first.text, "Fun")
    XCTAssertEqual(both[0].title, "Bills")
    XCTAssertFalse(second.isUnsaved)
    XCTAssertEqual(both[1].title, "Trips")
    // Changing the first again saves it.
    first.text = "Fun!"
    first.save(to: both[0]) {
      try context.save()
    }
    XCTAssertFalse(first.isUnsaved)
    XCTAssertEqual(both[0].title, "Fun!")
    XCTAssertTrue(
      NicknameDraft(both[1], isUnsaved: true)
        .isUnsaved
    )
  }

  /// A bank removed and linked again
  /// gives its accounts new IDs: nothing
  /// says which is which, so none takes
  /// a nickname over.
  func testLinkedAgainHasNoNickname()
    throws {
    let context = try context()
    let account = try account(context)
    account.nickname = "Bills"
    try context.save()
    var again = Pages.account("b0")
    again["name"] = account.name
    try apply(
      [Pages.page("i1", accounts: [again])],
      in: context
    )
    let left = try accounts(context)
    XCTAssertEqual(
      left.map(\.sourceID), ["b0"]
    )
    XCTAssertEqual(
      left.map(\.nickname), [""]
    )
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
