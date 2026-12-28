@testable import LessMoney
import XCTest

/// Which balances are out of date, and
/// which of the overview's sums that
/// marks.
@MainActor
final class OverviewStaleTests: XCTestCase {
  private let now = Date(
    timeIntervalSince1970: 1_768_478_400
  )

  private func account(
    _ kind: AccountKind,
    _ balance: Decimal?,
    asOf: Date
  ) -> Account {
    Account(
      name: "A",
      kind: kind,
      balance: balance,
      asOf: asOf,
      currency: "USD"
    )
  }

  func testStaleAfterThreeDays() {
    let limit = now - Overview.staleAfter
    XCTAssertFalse(
      Overview.isStale(limit, now: now)
    )
    XCTAssertTrue(
      Overview.isStale(limit - 1, now: now)
    )
    XCTAssertFalse(
      Overview.isStale(nil, now: now)
    )
  }

  /// A kind with a balance out of date is
  /// marked, and so is its block, for Net
  /// cash. An old account with no balance
  /// marks nothing: it's in no sum.
  func testOldBalancesMarkTheirSums() {
    let old = now - Overview.staleAfter - 1
    let overview = Overview(
      accounts: [
        account(.checking, 100, asOf: now),
        account(.credit, 30, asOf: old),
        account(.savings, nil, asOf: old),
        account(.loan, 5, asOf: now),
      ],
      now: now
    )
    let groups = overview.blocks
      .flatMap(\.groups)
    XCTAssertEqual(
      groups.map(\.isStale),
      [false, true, false, false]
    )
    XCTAssertEqual(
      overview.blocks.map(\.isStale),
      [true, false, false]
    )
  }
}
