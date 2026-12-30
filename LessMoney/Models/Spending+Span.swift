import Foundation

extension Spending {
  /// How long a period is, in the phone's
  /// calendar.
  enum Span: CaseIterable, Identifiable {
    case week, month, quarter, year

    var id: Self { self }

    var title: String {
      switch self {
      case .week:
        String(localized: "Week")
      case .month:
        String(localized: "Month")
      case .quarter:
        String(localized: "Quarter")
      case .year:
        String(localized: "Year")
      }
    }

    /// Its length, in calendar units.
    private var length: (
      unit: Calendar.Component, count: Int
    ) {
      switch self {
      case .week:
        (.weekOfYear, 1)
      case .month:
        (.month, 1)
      case .quarter:
        (.month, 3)
      case .year:
        (.year, 1)
      }
    }

    /// The first moment of the period
    /// `back` before the one with `now`,
    /// and the first one after it.
    func dates(
      back: Int,
      now: Date,
      calendar: Calendar
    ) -> (start: Date, end: Date) {
      let (unit, count) = length
      var first = calendar.dateInterval(
        of: unit, for: now
      )?.start ?? now
      if self == .quarter {
        // Calendar's own quarters aren't
        // reliable: count the months.
        let month = calendar.component(
          .month, from: first
        )
        first = calendar.date(
          byAdding: .month,
          value: -((month - 1) % 3),
          to: first
        ) ?? first
      }
      let start = calendar.date(
        byAdding: unit,
        value: -back * count,
        to: first
      ) ?? first
      let end = calendar.date(
        byAdding: unit,
        value: count,
        to: start
      ) ?? start
      return (start, end)
    }

    /// The period's name, e.g. January
    /// 2026; `last` is its last day.
    func name(
      _ start: Date,
      _ last: Date
    ) -> String {
      switch self {
      case .week:
        (start..<last).formatted(
          Date.IntervalFormatStyle(
            date: .abbreviated,
            time: .omitted
          )
        )
      case .month:
        start.formatted(
          .dateTime.month(.wide).year()
        )
      case .quarter:
        start.formatted(
          .dateTime.quarter(.abbreviated)
            .year()
        )
      case .year:
        start.formatted(.dateTime.year())
      }
    }

    /// The same, short enough to go under
    /// a bar.
    func label(_ start: Date) -> String {
      switch self {
      case .week:
        start.formatted(
          .dateTime.month(.defaultDigits)
            .day()
        )
      case .month:
        start.formatted(
          .dateTime.month(.abbreviated)
        )
      case .quarter:
        start.formatted(
          .dateTime.quarter(.abbreviated)
        )
      case .year:
        start.formatted(.dateTime.year())
      }
    }
  }
}
