@testable import LessMoney
import SwiftData
import XCTest

/// Spending tests' transactions, and their
/// totals on the tests' day.
@MainActor
protocol SpendingTesting: SyncTesting {}

extension SpendingTesting {
  /// A transaction in dollars, on a day
  /// without its century ("26-01-15"), on
  /// checking ("a0") or the card ("c0").
  func row(
    _ id: String,
    _ amount: String,
    _ day: String,
    _ category: String?,
    _ currency: String = "USD",
    on account: String = "a0"
  ) -> [String: Any] {
    SyncPages.entry(
      id,
      account: account,
      amount: amount,
      date: "20" + day,
      currency: currency,
      category: category
    )
  }

  func synced(
    _ rows: [[String: Any]]
  ) throws -> [Entry] {
    let context = try context()
    try apply(
      [
        SyncPages.page(
          accounts: [
            SyncPages.account("a0"),
            SyncPages.account(
              "c0", kind: "credit"
            ),
          ],
          added: rows
        ),
      ],
      in: context
    )
    return try entries(context)
  }

  func spending(
    _ entries: [Entry],
    _ span: Spending.Span = .month
  ) -> Spending {
    Spending(
      entries: entries,
      span: span,
      now: now,
      calendar: utc
    )
  }

  func amounts(
    _ sums: [Overview.Sum]
  ) -> [Decimal] {
    sums.map(\.amount)
  }
}
