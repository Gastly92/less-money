import Foundation

/// Money in and out that repeats, for the
/// Recurring screen.
extension SeedData {
  static func repeating(
    _ now: Date
  ) -> JSON {
    page(
      "bank",
      accounts: [checking],
      added: [
        ("Pay", "2100.00", [10, 24, 38]),
        ("Rent", "-1200.00", [20, 50, 80]),
        ("Gym", "-45.00", [60, 90, 120]),
      ]
      .flatMap { series($0, $1, $2, now) }
    )
  }

  static func late(_ now: Date) -> JSON {
    page(
      "bank",
      accounts: [checking],
      added: series(
        "Phone Plan",
        "-55.00",
        [34, 64, 94],
        now
      )
    )
  }

  /// `payee`'s, each of `days` before
  /// `now`.
  private static func series(
    _ payee: String,
    _ amount: String,
    _ days: [Int],
    _ now: Date
  ) -> [JSON] {
    days.map {
      entry(
        "\(payee) \($0)",
        on: "chk",
        payee,
        amount: amount,
        day: day($0, before: now)
      )
    }
  }
}
