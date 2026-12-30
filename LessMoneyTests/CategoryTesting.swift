@testable import LessMoney
import SwiftData
import XCTest

/// Category tests' bank, synced before
/// categories, and its refreshes.
@MainActor
protocol CategoryTesting: SyncTesting {}

extension CategoryTesting {
  var account: [[String: Any]] {
    [SyncPages.account("a0")]
  }

  /// A purchase, and one still pending.
  func rows(
    _ category: String? = nil
  ) -> [[String: Any]] {
    [
      SyncPages.entry(
        "t0", category: category
      ),
      SyncPages.entry(
        "p0",
        pending: true,
        category: category
      ),
    ]
  }

  /// A bank synced before categories.
  func before(
    _ context: ModelContext
  ) throws {
    try apply(
      [
        SyncPages.page(
          accounts: account,
          added: rows(),
          taxonomy: ""
        ),
      ],
      in: context
    )
  }

  /// The usual sync, from the saved
  /// cursor, after which a fill is due.
  func usual(
    _ context: ModelContext,
    staged: inout Syncing.Staged
  ) throws {
    let round = try apply(
      [
        SyncPages.page(
          accounts: account, cursor: "c2"
        ),
      ],
      in: context,
      staged: &staged
    )
    XCTAssertTrue(round.more)
    XCTAssertTrue(
      try Syncing.cursors(
        in: context, staged: staged
      ).isEmpty
    )
  }

  /// A whole refresh: the usual sync, then
  /// the history in `pages`.
  @discardableResult
  func refresh(
    _ context: ModelContext,
    history pages: [[String: Any]]
  ) throws -> Syncing.Round {
    var staged = Syncing.Staged()
    try usual(context, staged: &staged)
    var round = Syncing.Round()
    for page in pages {
      round = try apply(
        [page], in: context, staged: &staged
      )
    }
    return round
  }

  func categories(
    _ context: ModelContext
  ) throws -> [String: String?] {
    try Dictionary(
      uniqueKeysWithValues: entries(context)
        .map { ($0.sourceID, $0.category) }
    )
  }
}
