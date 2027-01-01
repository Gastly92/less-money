import Foundation

/// The line under a main screen's title:
/// that a refresh is under way, or how
/// fresh what's shown is.
extension BankStatus {
  struct Line: Equatable {
    let text: String
    /// Something went wrong.
    var isProblem = false
  }

  /// Nil until a refresh has run. `now`
  /// decides whether the time needs its
  /// day.
  func line(
    now: Date,
    calendar: Calendar = .current
  ) -> Line? {
    if isRefreshing {
      return Line(
        text: String(localized: "Updating…")
      )
    }
    let when = syncedAt.map { time in
      calendar.isDate(
        time, inSameDayAs: now
      )
        ? time.formatted(
          .dateTime.hour().minute()
        )
        : time.formatted(Self.time)
    }
    return switch result {
    case .failed, .refused:
      Line(
        text: Self.behind(since: when),
        isProblem: true
      )
    case .preparing where !unasked:
      Line(
        text: String(
          localized: "Getting transactions"
        )
      )
    case .preparing,
      .done where unasked:
      Line(
        text: String(
          localized:
            "Couldn't ask every bank"
        ),
        isProblem: true
      )
    case .done, nil:
      when.map {
        Line(
          text: String(
            localized: "Updated \($0)"
          )
        )
      }
    }
  }

  /// A refresh failed, the last that
  /// worked having ended at `when`.
  private static func behind(
    since when: String?
  ) -> String {
    guard let when else {
      return String(
        localized: "Couldn't update"
      )
    }
    return String(localized: """
      Couldn't update · last updated \
      \(when)
      """)
  }
}
