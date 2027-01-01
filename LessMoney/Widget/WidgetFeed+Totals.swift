import Foundation

/// The sums the widgets show: Net cash
/// under the newest transactions, and the
/// month's totals. Left out of the feed
/// with details hidden.
extension WidgetFeed {
  /// An exact amount, as text (-42.18).
  struct Money: Codable, Equatable,
    Identifiable, Sendable {
    let currency: String
    let amount: String

    var id: String { currency }

    var value: Decimal {
      WidgetFeed.decimal(amount) ?? 0
    }
  }

  /// A calendar month's totals, in each
  /// currency that has any.
  struct Month: Codable, Equatable,
    Sendable {
    let start: Date
    let totals: [Totals]
    /// Something isn't in the totals: a
    /// transaction nobody classified, or
    /// those from before a bank's first
    /// here.
    var isPartial = false
    /// The same for what was spent the
    /// month before, which then isn't
    /// shown.
    var isBeforePartial = false
  }

  /// One currency's.
  struct Totals: Codable, Equatable,
    Identifiable, Sendable {
    let income: Money
    /// Money out, less refunds.
    let spent: Money
    /// What was spent the month before.
    let before: Money

    var id: String { spent.currency }
  }

  private static let posix =
    Locale(identifier: "en_US_POSIX")

  static func decimal(
    _ text: String
  ) -> Decimal? {
    Decimal(string: text, locale: posix)
  }

  /// Made-up totals for the widget
  /// gallery's preview.
  static func sampleMonth(
    at now: Date
  ) -> Month {
    let money = {
      Money(currency: "USD", amount: $0)
    }
    return Month(
      start: now,
      totals: [
        Totals(
          income: money("4200.00"),
          spent: money("1284.60"),
          before: money("1910.25")
        ),
      ]
    )
  }
}
