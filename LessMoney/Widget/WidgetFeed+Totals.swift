import Foundation

/// The sums the spending widget shows: the
/// month's totals, and Net cash. Left out of
/// the feed with details hidden.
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
    /// A bank's transactions here begin
    /// after the month did.
    var isPartial = false
  }

  /// One currency's.
  struct Totals: Codable, Equatable,
    Identifiable, Sendable {
    let income: Money
    /// Money out, less refunds.
    let spent: Money

    var id: String { spent.currency }

    var difference: Money {
      let left = income.value - spent.value
      return Money(
        currency: id, amount: "\(left)"
      )
    }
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
          spent: money("1284.60")
        ),
      ]
    )
  }
}
