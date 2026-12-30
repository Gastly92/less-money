import Foundation

extension Ledger {
  /// How far back to list.
  enum Period: CaseIterable,
    Identifiable {
    case all, week, month, quarter
    /// Between two days the filter names.
    case custom

    var id: Self { self }

    /// How many days back, or nil for
    /// everything and for `custom`.
    var days: Int? {
      switch self {
      case .all, .custom:
        nil
      case .week:
        7
      case .month:
        30
      case .quarter:
        90
      }
    }

    /// Its name in the filter.
    var title: String {
      switch self {
      case .all:
        String(localized: "All time")
      case .week:
        String(localized: "Last 7 days")
      case .month:
        String(localized: "Last 30 days")
      case .quarter:
        String(localized: "Last 90 days")
      case .custom:
        String(localized: "Custom dates")
      }
    }
  }

  /// Which way money went.
  enum Flow: CaseIterable, Identifiable {
    case moneyIn, moneyOut

    var id: Self { self }

    /// Its name in the filter.
    var title: String {
      switch self {
      case .moneyIn:
        String(localized: "Money in")
      case .moneyOut:
        String(localized: "Money out")
      }
    }

    func includes(
      _ amount: Decimal
    ) -> Bool {
      self == .moneyIn
        ? amount > 0 : amount < 0
    }
  }

  /// Which transactions to list: an
  /// account's, a period's, those whose
  /// name holds some text, and those of a
  /// size, or that count one way.
  struct Filter: Hashable {
    /// The account listed; nil for all.
    var account: Account?
    var period = Period.all
    /// The first and last day listed when
    /// `period` is `custom`.
    var first: Date
    var last: Date
    /// What a listed name holds; empty
    /// for any name.
    var text = ""
    /// The smallest and largest amount
    /// listed, as typed, whether money in
    /// or out, each in its transaction's
    /// own currency (nothing is
    /// converted); empty for no limit.
    var least = ""
    var most = ""
    /// How the ones listed count toward
    /// the Spending screen; nil for any.
    var counted: Counted?
    /// Money in or out alone; nil for both.
    var flow: Flow?

    /// Everything, with the custom dates
    /// set to the 30 days up to `now`,
    /// counted in days of `calendar` as
    /// "Last 30 days" is: 30 times 24
    /// hours back lands a day early or
    /// late across a clock change.
    init(
      now: Date,
      calendar: Calendar = .current
    ) {
      first = calendar.date(
        byAdding: .day, value: -30, to: now
      ) ?? now
      last = now
    }

    /// What the Spending screen counted as
    /// `counted` in `period`, which way the
    /// money went if a total has only one.
    init(
      _ period: Spending.Period,
      _ counted: Counted,
      _ flow: Flow? = nil
    ) {
      self.init(now: period.last)
      self.period = .custom
      first = period.start
      self.counted = counted
      self.flow = flow
    }

    /// The first moment listed and the
    /// first one after the last, each nil
    /// for no limit, in whole days of
    /// `calendar`: a bank gives a
    /// transaction's day, stored as noon,
    /// so the first and last day count in
    /// full, whatever the time is `now`.
    func days(
      now: Date,
      calendar: Calendar
    ) -> (first: Date?, end: Date?) {
      if period == .custom {
        let final = calendar.startOfDay(
          for: last
        )
        return (
          calendar.startOfDay(for: first),
          calendar.date(
            byAdding: .day,
            value: 1,
            to: final
          )
        )
      }
      let today = calendar.startOfDay(
        for: now
      )
      let start = period.days.flatMap {
        calendar.date(
          byAdding: .day,
          value: -$0,
          to: today
        )
      }
      return (start, nil)
    }

    /// The smallest and largest amount
    /// listed, each nil for no limit or
    /// for text that isn't a number in
    /// `locale`.
    func sizes(
      in locale: Locale
    ) -> (least: Decimal?, most: Decimal?) {
      (
        Decimal(
          string: least, locale: locale
        ),
        Decimal(
          string: most, locale: locale
        )
      )
    }
  }
}
