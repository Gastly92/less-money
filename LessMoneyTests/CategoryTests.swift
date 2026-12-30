@testable import LessMoney
import SwiftData
import XCTest

/// Plaid's categories filled in for rows
/// stored without them, which adds and
/// deletes nothing.
@MainActor
final class CategoryTests: XCTestCase,
  CategoryTesting {
  private typealias Pages = SyncPages

  /// Rows stored without get theirs, and
  /// nothing else: one the history has
  /// and the phone doesn't isn't added,
  /// and the saved cursor stays.
  func testFillsStoredRows() throws {
    let context = try context()
    try before(context)
    let round = try refresh(
      context,
      history: [
        Pages.page(
          added: [
            Pages.entry(
              "t0",
              amount: "-1.00",
              category: "INCOME",
              detail: "INCOME_SALARY"
            ),
            Pages.entry("new"),
          ],
          cursor: "h1"
        ),
      ]
    )
    XCTAssertEqual(round, Syncing.Round())
    XCTAssertEqual(
      try categories(context),
      ["p0": nil, "t0": "INCOME"]
    )
    let filled = try entries(context).last
    XCTAssertEqual(
      filled?.detail, "INCOME_SALARY"
    )
    XCTAssertEqual(
      filled?.amount,
      Decimal(string: "-12.50")
    )
    let bank = try bank(context)
    XCTAssertEqual(bank.cursor, "c2")
    XCTAssertEqual(bank.taxonomy, "v2")
    XCTAssertFalse(
      try XCTUnwrap(
        accounts(context).first
      ).isClosed
    )
  }

  /// Empty, partial or unknown history
  /// deletes nothing, pending or posted,
  /// and the next refresh fills again.
  func testPartHistoryDeletesNothing()
    throws {
    let context = try context()
    try before(context)
    let older = Pages.entry(
      "t9", date: "2025-12-01"
    )
    for added in [[], [older]] {
      try refresh(
        context,
        history: [
          Pages.page(
            added: added, complete: false
          ),
        ]
      )
      XCTAssertEqual(
        try categories(context),
        ["p0": nil, "t0": nil]
      )
      XCTAssertTrue(
        try bank(context).taxonomy.isEmpty
      )
    }
    try refresh(
      context,
      history: [
        Pages.page(added: rows("INCOME")),
      ]
    )
    XCTAssertEqual(
      try categories(context),
      ["p0": "INCOME", "t0": "INCOME"]
    )
  }

  /// What Plaid says it removed or
  /// replaced since the saved cursor goes,
  /// in the sync before the fill.
  func testSavedCursorStillRemoves()
    throws {
    let context = try context()
    try before(context)
    try apply(
      [
        Pages.page(
          accounts: account,
          added: [
            Pages.entry(
              "t1",
              replaces: "p0",
              category: "INCOME"
            ),
          ],
          removed: ["t0"],
          cursor: "c2"
        ),
      ],
      in: context
    )
    XCTAssertEqual(
      try categories(context),
      ["t1": "INCOME"]
    )
  }

  /// A history whose pages don't all have
  /// categories, in either order, isn't
  /// done: the next refresh fills again.
  func testMixedPagesFillAgain() throws {
    let context = try context()
    try before(context)
    for (first, second) in [
      ("v2", ""), ("", "v2"),
    ] {
      try refresh(
        context,
        history: [
          Pages.page(
            added: [rows("INCOME")[0]],
            cursor: "h1",
            more: true,
            taxonomy: first
          ),
          Pages.page(
            added: [rows("INCOME")[1]],
            cursor: "h2",
            taxonomy: second
          ),
        ]
      )
      XCTAssertTrue(
        try bank(context).taxonomy.isEmpty
      )
    }
    // Each time, the page with them
    // filled its row.
    XCTAssertEqual(
      try categories(context),
      ["p0": "INCOME", "t0": "INCOME"]
    )
  }
}
