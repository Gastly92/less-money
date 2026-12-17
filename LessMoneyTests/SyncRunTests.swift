@testable import LessMoney
import SwiftData
import XCTest

/// Runs of pages: stored only once they
/// end, and dropped whole when Plaid starts
/// them again or the bank goes.
@MainActor
final class SyncRunTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  /// A run's first page: an account, a
  /// transaction and a pending one.
  private var opening: [String: Any] {
    Pages.page(
      accounts: [Pages.account("a0")],
      added: [
        Pages.entry("t0"),
        Pages.entry("p0", pending: true),
      ],
      cursor: "c1",
      more: true
    )
  }

  /// A run's pages are stored together, in
  /// order, once its last page comes; the
  /// cursor sent meanwhile is the newest.
  func testRunStoredAtItsEnd() throws {
    let context = try context()
    var staged = Syncing.Staged()
    let round = try apply(
      [opening], in: context, staged: &staged
    )
    XCTAssertEqual(
      round, Syncing.Round(more: true)
    )
    XCTAssertTrue(
      try accounts(context).isEmpty
    )
    XCTAssertTrue(
      try context.fetch(
        FetchDescriptor<Bank>()
      ).isEmpty
    )
    XCTAssertEqual(
      try Syncing.cursors(
        in: context, staged: staged
      ),
      ["i0": "c1"]
    )
    try apply(
      [
        Pages.page(
          added: [Pages.entry("t1")],
          removed: ["p0"],
          cursor: "c2"
        ),
      ],
      in: context,
      staged: &staged
    )
    XCTAssertEqual(
      try entries(context).map(\.sourceID),
      ["t0", "t1"]
    )
    XCTAssertEqual(
      try bank(context).cursor, "c2"
    )
    XCTAssertEqual(
      try Syncing.cursors(
        in: context, staged: staged
      ),
      ["i0": "c2"]
    )
  }

  /// A run Plaid starts again leaves
  /// nothing behind: the new run starts
  /// from the stored cursor, and only its
  /// own changes are stored.
  func testRestartDropsRun() throws {
    let context = try context()
    var staged = Syncing.Staged()
    try apply(
      [
        Pages.page(
          accounts: [Pages.account("a0")],
          added: [Pages.entry("t0")],
          cursor: "c1",
          more: true
        ),
      ],
      in: context,
      staged: &staged
    )
    let round = try apply(
      [Pages.failed("i0", "restart")],
      in: context,
      staged: &staged
    )
    XCTAssertEqual(
      round, Syncing.Round(more: true)
    )
    XCTAssertTrue(
      try accounts(context).isEmpty
    )
    XCTAssertTrue(
      try Syncing.cursors(
        in: context, staged: staged
      ).isEmpty
    )
    try apply(
      [
        Pages.page(
          accounts: [Pages.account("a0")],
          added: [Pages.entry("t1")],
          cursor: "c9"
        ),
      ],
      in: context,
      staged: &staged
    )
    XCTAssertEqual(
      try entries(context).map(\.sourceID),
      ["t1"]
    )
  }

  /// A run cut short by an unreachable
  /// bank, a sign-in or the bank going is
  /// dropped; the stored cursor stays.
  func testCutShortRunsDrop() throws {
    let context = try context()
    try apply(
      [Pages.page(cursor: "c1")],
      in: context
    )
    var staged = Syncing.Staged()
    for cut in [
      Pages.failed("i0", "unavailable"),
      Pages.failed("i0", "reconnect"),
      Pages.page("i1"),
    ] {
      try apply(
        [
          Pages.page(
            added: [Pages.entry("t0")],
            cursor: "c2",
            more: true
          ),
        ],
        in: context,
        staged: &staged
      )
      try apply(
        [cut], in: context, staged: &staged
      )
      XCTAssertTrue(
        try entries(context).isEmpty
      )
      XCTAssertNotEqual(
        try Syncing.cursors(
          in: context, staged: staged
        )["i0"],
        "c2"
      )
    }
  }
}
