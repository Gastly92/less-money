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

  /// The totals of the month `day` is in,
  /// with what was spent the month before.
  static func month(
    of entries: [Entry],
    at day: Date,
    calendar: Calendar = .current
  ) -> Month {
    let spending = Spending(
      entries: entries,
      span: .month,
      now: day,
      calendar: calendar
    )
    let this = spending.periods[0]
    let last = spending.periods[1]
    let sums = this.tally
    let totals = spending.currencies.indices
      .map {
        Totals(
          income: Money(sums.income[$0]),
          spent: Money(sums.spent[$0]),
          before: Money(last.tally.spent[$0])
        )
      }
    return Month(
      start: this.start,
      totals: totals.filter { some in
        some.income.value != 0
          || some.spent.value != 0
          || some.before.value != 0
      },
      isPartial: this.isShort
        || !sums.unplacedIn.isEmpty
        || !sums.unplacedOut.isEmpty,
      isBeforePartial: last.isShort
        || !last.tally.unplacedOut.isEmpty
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
