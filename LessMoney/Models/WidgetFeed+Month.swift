import Foundation

/// The widgets' sums, worked out as the
/// overview and the Spending screen do.
extension WidgetFeed {
  /// Net cash of the open `accounts`.
  static func cash(
    of accounts: [Account]
  ) -> [Money] {
    Overview.netCash(
      of: accounts.filter { !$0.isClosed }
    )
    .map(Money.init)
  }

  /// The totals of the month `day` is in,
  /// with what was spent the month before.
  static func month(
    of entries: [Entry],
    at day: Date,
    calendar: Calendar = .current
  ) -> Month {
    let codes = Set(entries.map(\.currency))
      .sorted()
    let span = Spending.Span.month
    let tally = { (back: Int) in
      let (start, end) = span.dates(
        back: back,
        now: day,
        calendar: calendar
      )
      return Tally(
        entries.filter {
          $0.date >= start && $0.date < end
        },
        in: codes
      )
    }
    let (this, last) = (tally(0), tally(1))
    let totals = codes.indices.map {
      Totals(
        income: Money(this.income[$0]),
        spent: Money(this.spent[$0]),
        before: Money(last.spent[$0])
      )
    }
    return Month(
      start: span.dates(
        back: 0, now: day, calendar: calendar
      )
      .start,
      totals: totals.filter { some in
        some.income.value != 0
          || some.spent.value != 0
          || some.before.value != 0
      }
    )
  }
}

extension WidgetFeed.Money {
  init(_ sum: Overview.Sum) {
    self.init(
      currency: sum.currency,
      amount: "\(sum.amount)"
    )
  }
}
