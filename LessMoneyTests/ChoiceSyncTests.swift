@testable import LessMoney
import SwiftData
import XCTest

/// The user's choice of how to count a
/// transaction outlasts syncs, and goes from
/// a pending one to the posted one.
@MainActor
final class ChoiceSyncTests: XCTestCase,
  CategoryTesting {
  private typealias Pages = SyncPages

  private func choices(
    _ context: ModelContext
  ) throws -> [String?] {
    try entries(context).map(\.countAsRaw)
  }

  /// A bank whose rows are all ignored.
  private func ignored() throws
    -> ModelContext {
    let context = try context()
    try apply(
      [
        Pages.page(
          accounts: account,
          added: rows("INCOME")
        ),
      ],
      in: context
    )
    for entry in try entries(context) {
      entry.choice = .ignored
    }
    return context
  }

  func testChangeKeepsChoice() throws {
    let context = try ignored()
    try apply(
      [
        Pages.page(
          accounts: account,
          modified: rows("TRAVEL")
        ),
      ],
      in: context
    )
    XCTAssertEqual(
      try choices(context),
      ["ignored", "ignored"]
    )
    XCTAssertEqual(
      try categories(context),
      ["p0": "TRAVEL", "t0": "TRAVEL"]
    )
  }

  func testPostedTakesChoice() throws {
    let context = try ignored()
    try apply(
      [
        Pages.page(
          accounts: account,
          added: [
            Pages.entry(
              "t1", replaces: "p0"
            ),
            Pages.entry("t2"),
          ]
        ),
      ],
      in: context
    )
    XCTAssertEqual(
      try choices(context),
      ["ignored", "ignored", nil]
    )
  }

  /// The pending one removed a page before
  /// the posted one comes; and that one
  /// sent again keeps a newer choice.
  func testRemovedPageBefore() throws {
    let context = try ignored()
    let posted = Pages.page(
      accounts: account,
      added: [
        Pages.entry("t1", replaces: "p0"),
      ]
    )
    var staged = Syncing.Staged()
    try apply(
      [
        Pages.page(
          accounts: account,
          removed: ["p0"],
          more: true
        ),
      ],
      in: context,
      staged: &staged
    )
    try apply(
      [posted], in: context, staged: &staged
    )
    XCTAssertEqual(
      try choices(context),
      ["ignored", "ignored"]
    )
    try entries(context).last?.choice =
      .spending
    try apply([posted], in: context)
    XCTAssertEqual(
      try choices(context),
      ["ignored", "spending"]
    )
  }
}
