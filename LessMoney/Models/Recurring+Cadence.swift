import Foundation

extension Recurring {
  /// How often something repeats.
  enum Cadence: CaseIterable {
    case weekly, biweekly, monthly
    case quarterly, yearly

    var title: String {
      switch self {
      case .weekly:
        String(localized: "Weekly")
      case .biweekly:
        String(localized: "Every 2 weeks")
      case .monthly:
        String(localized: "Monthly")
      case .quarterly:
        String(localized: "Quarterly")
      case .yearly:
        String(localized: "Yearly")
      }
    }

    /// How many days apart two in a row
    /// may be: weekends and holidays move
    /// a charge by a few.
    var gap: ClosedRange<Int> {
      switch self {
      case .weekly:
        5...9
      case .biweekly:
        11...17
      case .monthly:
        26...35
      case .quarterly:
        84...98
      case .yearly:
        355...375
      }
    }

    /// How many days late the next one can
    /// be before it counts as stopped.
    var grace: Int {
      switch self {
      case .weekly:
        4
      case .biweekly:
        7
      case .monthly:
        10
      case .quarterly:
        21
      case .yearly:
        30
      }
    }

    /// The time between two, in calendar
    /// units.
    private var step: (
      unit: Calendar.Component, count: Int
    ) {
      switch self {
      case .weekly:
        (.day, 7)
      case .biweekly:
        (.day, 14)
      case .monthly:
        (.month, 1)
      case .quarterly:
        (.month, 3)
      case .yearly:
        (.year, 1)
      }
    }

    /// The day the one `times` after `last`
    /// is expected.
    func date(
      _ times: Int,
      after last: Date,
      calendar: Calendar
    ) -> Date {
      calendar.date(
        byAdding: step.unit,
        value: step.count * times,
        to: last
      ) ?? last
    }
  }
}
