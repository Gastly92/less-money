@testable import LessMoney
import SwiftData
import XCTest

/// Storing sync pages: banks that fail,
/// want their sign-in again or go.
@MainActor
final class SyncBankTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  var store: ModelContainer?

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
