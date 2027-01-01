@testable import LessMoney
import SwiftData
import XCTest

/// A bank linked moments ago: Plaid sends
/// its accounts before its transactions,
/// and the refresh says they're still
/// coming.
@MainActor
final class PreparingTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "preparing.\(UUID())"
  ) ?? .standard

  /// Accounts with no transactions yet,
  /// and no cursor: start over next time.
  private var early: [String: Any] {
    SyncPages.page(
      accounts: [SyncPages.account("a0")],
      cursor: "",
      preparing: true
    )
  }

  func testRoundSaysPreparing() throws {
    let context = try context()
    let round = try apply(
      [early], in: context
    )
    XCTAssertTrue(round.preparing)
    XCTAssertEqual(
      try accounts(context).count, 1
    )
    XCTAssertTrue(
      try Syncing.cursors(in: context)
        .isEmpty
    )
    let later = try apply(
      [SyncPages.page()], in: context
    )
    XCTAssertFalse(later.preparing)
  }

  func testRefreshSaysPreparing()
    async throws {
    let context = try context()
    let web = try TestWeb([
      TestWeb.sync([early]),
    ])
    let refresher = Refresher(
      tokens: MemoryTokens(
        "https://x.example\nt0"
      ),
      defaults: defaults,
      transport: web
    )
    await refresher.run(
      in: context, now: now
    )
    XCTAssertEqual(
      defaults.string(
        forKey: SyncResult.key
      ),
      "preparing"
    )
    XCTAssertEqual(
      defaults.double(
        forKey: SyncResult.timeKey
      ),
      now.timeIntervalSinceReferenceDate
    )
  }

  func testStatusSaysPreparing() {
    let status = BankStatus(
      banks: [],
      accounts: [],
      result: "preparing"
    )
    XCTAssertEqual(
      status.problem,
      "Plaid is still getting the "
        + "transactions. Refresh again "
        + "in a minute."
    )
  }
}
