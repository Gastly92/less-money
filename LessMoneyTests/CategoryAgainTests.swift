@testable import LessMoney
import SwiftData
import XCTest

/// When categories are filled in again: a
/// backend that stopped sending them, and
/// a run Plaid starts again.
@MainActor
final class CategoryAgainTests: XCTestCase,
  CategoryTesting {
  private typealias Pages = SyncPages

  /// An older backend's changes keep the
  /// categories known, and one that sends
  /// them again fills in the rest. A null
  /// from it clears one.
  func testOlderBackendKeepsThem() throws {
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
    XCTAssertEqual(
      try bank(context).taxonomy, "v2"
    )
    let round = try apply(
      [
        Pages.page(
          accounts: account,
          added: [Pages.entry("t1")],
          modified: rows(),
          taxonomy: ""
        ),
      ],
      in: context
    )
    // Nothing to fill from yet.
    XCTAssertFalse(round.more)
    XCTAssertEqual(
      try categories(context),
      [
        "p0": "INCOME", "t0": "INCOME",
        "t1": nil,
      ]
    )
    try refresh(
      context,
      history: [
        Pages.page(added: [
          Pages.entry("t0"),
          Pages.entry(
            "t1", category: "TRAVEL"
          ),
        ]),
      ]
    )
    XCTAssertEqual(
      try categories(context),
      [
        "p0": "INCOME", "t0": nil,
        "t1": "TRAVEL",
      ]
    )
  }

  /// A fill Plaid starts again does so
  /// from the beginning; one refresh fills
  /// a bank only once.
  func testFillStartsAgainOnce() throws {
    let context = try context()
    try before(context)
    var staged = Syncing.Staged()
    try usual(context, staged: &staged)
    try apply(
      [Pages.failed("i0", "restart")],
      in: context,
      staged: &staged
    )
    XCTAssertTrue(
      try Syncing.cursors(
        in: context, staged: staged
      ).isEmpty
    )
    try apply(
      [Pages.page(complete: false)],
      in: context,
      staged: &staged
    )
    XCTAssertEqual(
      try Syncing.cursors(
        in: context, staged: staged
      ),
      ["i0": "c2"]
    )
    let round = try apply(
      [Pages.page(accounts: account)],
      in: context,
      staged: &staged
    )
    XCTAssertFalse(round.more)
  }
}
