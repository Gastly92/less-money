import Foundation

/// What the Transactions screen lists:
/// every transaction, newest first, or
/// those of one account or a recent
/// period.
struct Ledger {
  /// How far back to list.
  enum Period: CaseIterable,
    Identifiable {
    case all, week, month, quarter

    var id: Self { self }

    /// How many days back, or nil for
    /// everything.
    var days: Int? {
      switch self {
      case .all:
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
      }
    }
  }

  /// The transactions listed, newest
  /// first.
  let entries: [Entry]
  /// What to say when none is listed.
  let note: String

  /// `all`, kept to `account`'s (nil:
  /// every account's) and to `period`
  /// back from `now`, in whole days of
  /// `calendar`: a bank gives a
  /// transaction's day, stored as noon,
  /// so the day `period` reaches back to
  /// counts in full, whatever the time
  /// is now.
  init(
    entries all: [Entry],
    account: Account?,
    period: Period,
    now: Date,
    calendar: Calendar = .current
  ) {
    let today = calendar.startOfDay(
      for: now
    )
    let first = period.days.flatMap {
      calendar.date(
        byAdding: .day,
        value: -$0,
        to: today
      )
    }
    let kept = all.filter { entry in
      let mine = account == nil
        || entry.account === account
      let recent = first.map {
        entry.date >= $0
      } ?? true
      return mine && recent
    }
    entries = Entry.newestFirst(kept)
    note = all.isEmpty
      ? String(localized: """
        No transactions yet. Link a bank \
        to see them here.
        """)
      : String(localized: """
        No transactions match. Try another \
        account or period.
        """)
  }
}
