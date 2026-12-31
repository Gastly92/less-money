@testable import LessMoney
import XCTest

/// What Net cash looks like.
@MainActor
final class MoodTests: XCTestCase {
  private func account(
    _ kind: AccountKind,
    _ balance: Decimal?,
    in currency: String = "USD"
  ) -> Account {
    Account(
      name: "A",
      kind: kind,
      balance: balance,
      asOf: nil,
      currency: currency
    )
  }

  /// Net cash's mood: none when it's even,
  /// missing or not the same in every
  /// currency.
  func testMood() {
    let held = account(.checking, 10)
    let owed = account(.credit, 25)
    let euros = account(
      .checking, 5, in: "EUR"
    )
    let even = account(.credit, 10)
    let cases: [
      ([Account], Overview.Mood?)
    ] = [
      ([held], .rich),
      ([held, euros], .rich),
      ([held, owed], .broke),
      ([held, owed, euros], nil),
      ([held, even], nil),
      ([account(.checking, nil)], nil),
      ([account(.savings, 10)], nil),
    ]
    for (accounts, mood) in cases {
      XCTAssertEqual(
        Overview(
          accounts: accounts, now: .now
        )
        .mood,
        mood
      )
    }
  }
}
