@testable import LessMoney
import SwiftData
import XCTest

/// Nicknames when a bank is removed and
/// linked again: its accounts come back
/// with new IDs.
@MainActor
final class NicknameSyncTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  /// An account with the bank's name
  /// `name`.
  private func named(
    _ id: String,
    _ name: String,
    kind: String = "checking"
  ) -> [String: Any] {
    var made = Pages.account(id, kind: kind)
    made["name"] = name
    return made
  }

  /// Stores bank "i0" with `accounts`,
  /// each nicknamed after its ID.
  private func link(
    _ accounts: [[String: Any]],
    in context: ModelContext
  ) throws {
    try apply(
      [Pages.page("i0", accounts: accounts)],
      in: context
    )
    for account in try self.accounts(
      context
    ) {
      account.nickname =
        "My \(account.sourceID)"
    }
    try context.save()
  }

  private func nicknames(
    _ context: ModelContext
  ) throws -> [String: String] {
    Dictionary(
      uniqueKeysWithValues:
        try accounts(context).map {
          ($0.sourceID, $0.nickname)
        }
    )
  }

  /// The same name and kind at the new
  /// bank takes the nickname, once;
  /// another name or kind doesn't.
  func testLinkedAgainKeepsNickname()
    throws {
    let context = try context()
    try link(
      [named("a0", "Everyday")],
      in: context
    )
    try apply(
      [
        Pages.page(
          "i1",
          accounts: [
            named("b0", "Everyday"),
            named("b1", "Everyday"),
            named("b2", "Rainy day"),
            named(
              "b3",
              "Everyday",
              kind: "savings"
            ),
          ]
        ),
      ],
      in: context
    )
    let found = try nicknames(context)
    XCTAssertNil(found["a0"])
    XCTAssertEqual(
      found.filter { $0.value == "My a0" }
        .count,
      1
    )
    XCTAssertEqual(found["b2"], "")
    XCTAssertEqual(found["b3"], "")
  }

  /// Two removed accounts alike: neither
  /// nickname is guessed at.
  func testTwoAlikeKeepNone() throws {
    let context = try context()
    try link(
      [
        named("a0", "Everyday"),
        named("a1", "Everyday"),
      ],
      in: context
    )
    try apply(
      [
        Pages.page(
          "i1",
          accounts: [
            named("b0", "Everyday"),
          ]
        ),
      ],
      in: context
    )
    XCTAssertEqual(
      try nicknames(context), ["b0": ""]
    )
  }

  /// The new bank's run ends a reply
  /// after the old one went: still the
  /// same refresh. A bank's own account
  /// that stays is never renamed.
  func testKeptAcrossARefreshsReplies()
    throws {
    let context = try context()
    try link(
      [named("a0", "Everyday")],
      in: context
    )
    var staged = Syncing.Staged()
    let page = Pages.page(
      "i1",
      accounts: [named("b0", "Everyday")],
      more: true
    )
    try apply(
      [page], in: context, staged: &staged
    )
    XCTAssertEqual(
      staged.nicknames,
      ["checking Everyday": "My a0"]
    )
    try apply(
      [
        Pages.page(
          "i1",
          accounts: [
            named("b0", "Everyday"),
          ],
          cursor: "c2"
        ),
      ],
      in: context,
      staged: &staged
    )
    XCTAssertEqual(
      try nicknames(context),
      ["b0": "My a0"]
    )
    XCTAssertTrue(staged.nicknames.isEmpty)
  }

  /// A later refresh starts afresh: an
  /// account that's new then gets none.
  func testOnlyWithinOneRefresh() throws {
    let context = try context()
    try link(
      [named("a0", "Everyday")],
      in: context
    )
    try apply([], in: context)
    try apply(
      [
        Pages.page(
          "i1",
          accounts: [
            named("b0", "Everyday"),
          ]
        ),
      ],
      in: context
    )
    XCTAssertEqual(
      try nicknames(context), ["b0": ""]
    )
  }
}
