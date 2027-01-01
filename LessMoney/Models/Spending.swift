import Foundation

/// What the Spending screen shows: income
/// and spending in the latest periods, by
/// how each transaction counts
/// (`Counted`). Currencies are never added
/// together.
struct Spending {
  /// One period and its totals.
  struct Period: Identifiable {
    /// How many periods back; 0 is now's.
    let id: Int
    let name: String
    /// The name, cut short for a bar.
    let label: String
    let start: Date
    /// Its last day.
    let last: Date
    let tally: Tally
    /// A bank's transactions begin after it
    /// does, so some may be missing.
    let isShort: Bool
    /// Why its totals may be low.
    let notes: [String]
  }

  /// A period's bars in one currency.
  struct Bar: Identifiable {
    let id: Int
    let name: String
    let label: String
    let income: Decimal
    let spent: Decimal
    /// How tall: 1 is the largest of every
    /// period's.
    let incomeLevel: Double
    let spentLevel: Double
    /// The period isn't all there.
    let isPartial: Bool
  }

  /// How many periods show.
  static let count = 6

  /// The latest periods, newest first.
  let periods: [Period]
  /// The transactions' currency codes, A to
  /// Z.
  let currencies: [String]

  init(
    entries: [Entry],
    span: Span,
    now: Date,
    calendar: Calendar = .current
  ) {
    let codes = Set(entries.map(\.currency))
      .sorted()
    let history = Self.history(entries)
    currencies = codes
    periods = (0..<Self.count).map { back in
      let (start, end) = span.dates(
        back: back,
        now: now,
        calendar: calendar
      )
      let last = calendar.date(
        byAdding: .day, value: -1, to: end
      ) ?? end
      let tally = Tally(
        entries.filter {
          $0.date >= start && $0.date < end
        },
        in: codes
      )
      let began = history.map(
        calendar.startOfDay
      ) ?? start
      return Period(
        id: back,
        name: span.name(start, last),
        label: span.label(start),
        start: start,
        last: last,
        tally: tally,
        isShort: began > start,
        notes: Self.notes(
          isOpen: back == 0,
          isShort: began > start
        )
      )
    }
  }

  /// When every bank's transactions had
  /// begun: the latest of their first ones.
  /// A period from before may lack some.
  private static func history(
    _ entries: [Entry]
  ) -> Date? {
    let banks = Dictionary(
      grouping: entries
    ) { $0.account?.bankID }
    return banks.values
      .compactMap { bank in
        bank.map(\.date).min()
      }
      .max()
  }

  private static func notes(
    isOpen: Bool,
    isShort: Bool
  ) -> [String] {
    var found: [String] = []
    if isOpen {
      found.append(String(localized: """
        This period isn't over yet.
        """))
    }
    if isShort {
      found.append(String(localized: """
        A bank's first transactions here \
        are from after this period began, \
        so some may be missing.
        """))
    }
    return found
  }

  /// The bars in `currency`, oldest first.
  func bars(_ currency: String) -> [Bar] {
    let all = periods.map { period in
      (
        period,
        Self.amount(
          period.tally.income, currency
        ),
        Self.amount(
          period.tally.spent, currency
        )
      )
    }
    let top = all.flatMap { [$1, $2] }
      .max() ?? 0
    return all.reversed().map {
      Bar(
        id: $0.id,
        name: $0.name,
        label: $0.label,
        income: $1,
        spent: $2,
        incomeLevel: Self.level($1, of: top),
        spentLevel: Self.level($2, of: top),
        isPartial: !$0.notes.isEmpty
      )
    }
  }

  private static func amount(
    _ sums: [Overview.Sum],
    _ currency: String
  ) -> Decimal {
    sums.first { $0.currency == currency }?
      .amount ?? 0
  }

  /// `amount` as a share of `top`: none
  /// when refunds outweigh what was spent.
  private static func level(
    _ amount: Decimal,
    of top: Decimal
  ) -> Double {
    guard amount > 0, top > 0 else {
      return 0
    }
    return Double("\(amount / top)") ?? 0
  }
}
