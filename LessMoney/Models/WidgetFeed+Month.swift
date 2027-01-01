import Foundation

/// The widgets' sums, worked out as the
/// overview and the Spending screen do.
extension WidgetFeed {
  /// Net cash of the open `accounts`. Nil
  /// when one it comes from has no balance:
  /// the overview says what it leaves out,
  /// but the widget has no room to.
  static func cash(
    of accounts: [Account]
  ) -> [Money]? {
    let open = accounts.filter {
      !$0.isClosed
        && [.checking, .credit]
          .contains($0.kind)
    }
    let isWhole = open.allSatisfy {
      $0.balance != nil
    }
    return isWhole
      ? Overview.netCash(of: open)
        .map(Money.init)
      : nil
  }

  /// The totals of the month `day` is in.
  static func month(
    of entries: [Entry],
    at day: Date,
    calendar: Calendar = .current
  ) -> Month {
    let made = Spending(
      entries: entries,
      span: .month,
      now: day,
      calendar: calendar
    )
    let this = made.periods[0]
    let totals = zip(
      this.tally.income, this.tally.spent
    )
    .map {
      Totals(
        income: Money($0), spent: Money($1)
      )
    }
    return Month(
      start: this.start,
      totals: totals.filter {
        $0.income.value != 0
          || $0.spent.value != 0
      },
      isPartial: this.isShort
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
