@testable import LessMoney
import SwiftData
import XCTest

/// Plaid's categories: stored with each
/// transaction, and fetched once for the
/// ones stored before the app kept them.
@MainActor
final class CategoryTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  /// A bank synced before categories: a
  /// purchase, an older one, and two
  /// still pending.
  private func before(
    _ context: ModelContext
  ) throws {
    try apply(
      [
        Pages.page(
          accounts: [
            Pages.account("a0"),
            Pages.account("a1"),
          ],
          added: [
            Pages.entry("t0"),
            Pages.entry(
              "old", date: "2025-10-01"
            ),
            Pages.entry(
              "gone", date: "2026-01-13"
            ),
            Pages.entry("p0", pending: true),
            Pages.entry("p1", pending: true),
            Pages.entry("c0", account: "a1"),
          ],
          taxonomy: ""
        ),
      ],
      in: context
    )
  }

  /// The bank's history from the start,
  /// with categories. Account a1 closed
  /// meanwhile, p0 posted as t1, and p1
  /// and "gone" were removed.
  private func again(
    more: Bool = false,
    preparing: Bool = false
  ) -> [String: Any] {
    Pages.page(
      accounts: [Pages.account("a0")],
      added: preparing ? [] : [
        Pages.entry(
          "first", date: "2025-12-01"
        ),
        Pages.entry(
          "t0",
          category: "INCOME",
          detail: "INCOME_SALARY"
        ),
        Pages.entry("t1", replaces: "p0"),
      ],
      cursor: preparing ? "" : "c2",
      more: more,
      preparing: preparing
    )
  }

  private func ids(
    _ context: ModelContext
  ) throws -> [String] {
    try entries(context).map(\.sourceID)
  }

  /// A bank with no categories yet starts
  /// over, once: its rows are updated, not
  /// doubled.
  func testOldRowsGetCategories() throws {
    let context = try context()
    try before(context)
    XCTAssertEqual(
      try bank(context).cursor, "c1"
    )
    XCTAssertTrue(
      try Syncing.cursors(in: context)
        .isEmpty
    )
    try apply([again()], in: context)
    let rows = try entries(context)
    let known = rows.first {
      $0.sourceID == "t0"
    }
    XCTAssertEqual(
      known?.category, "INCOME"
    )
    XCTAssertEqual(
      known?.detail, "INCOME_SALARY"
    )
    let posted = try XCTUnwrap(
      rows.first { $0.sourceID == "t1" }
    )
    XCTAssertNil(posted.category)
    XCTAssertNil(posted.detail)
    XCTAssertEqual(
      try Syncing.cursors(in: context),
      ["i0": "c2"]
    )
  }

  /// Starting over drops what the bank
  /// removed, and keeps what is older than
  /// the history sent or on an account
  /// that closed.
  func testStartingOverDropsRemoved()
    throws {
    let context = try context()
    try before(context)
    try apply([again()], in: context)
    XCTAssertEqual(
      try ids(context),
      ["c0", "first", "old", "t0", "t1"]
    )
  }

  /// A later sync leaves out what hasn't
  /// changed, and that stays.
  func testLaterSyncDropsNothing() throws {
    let context = try context()
    try before(context)
    try apply([again()], in: context)
    try apply(
      [
        Pages.page(
          accounts: [Pages.account("a0")],
          added: [
            Pages.entry(
              "t2", date: "2025-12-02"
            ),
          ],
          cursor: "c3"
        ),
      ],
      in: context
    )
    XCTAssertEqual(
      try ids(context),
      [
        "c0", "first", "old", "t0", "t1",
        "t2",
      ]
    )
  }

  /// While Plaid has no transactions to
  /// send, nothing goes, and the next sync
  /// starts over again.
  func testPreparingDropsNothing() throws {
    let context = try context()
    try before(context)
    let count = try ids(context).count
    try apply(
      [again(preparing: true)], in: context
    )
    XCTAssertEqual(
      try ids(context).count, count
    )
    XCTAssertTrue(
      try Syncing.cursors(in: context)
        .isEmpty
    )
    try apply([again()], in: context)
    XCTAssertFalse(
      try ids(context).contains("gone")
    )
  }

  /// A run counts every page's
  /// transactions as sent. One whose first
  /// page came without categories (the
  /// backend updated midway) starts over
  /// next time.
  func testRunOfPages() throws {
    let context = try context()
    try before(context)
    for (first, left) in [
      ("", true), ("v2", false),
    ] {
      var staged = Syncing.Staged()
      var page = again(more: true)
      page["taxonomy"] = first
      try apply(
        [page], in: context, staged: &staged
      )
      try apply(
        [
          Pages.page(
            accounts: [Pages.account("a0")],
            added: [Pages.entry("t3")],
            cursor: "c4"
          ),
        ],
        in: context,
        staged: &staged
      )
      XCTAssertEqual(
        try ids(context),
        [
          "c0", "first", "old", "t0", "t1",
          "t3",
        ]
      )
      XCTAssertEqual(
        try Syncing.cursors(in: context)
          .isEmpty,
        left
      )
    }
  }
}
