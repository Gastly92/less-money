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
    var days: Double? {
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
  /// back from `now`.
  init(
    entries all: [Entry],
    account: Account?,
    period: Period,
    now: Date
  ) {
    let first = period.days.map {
      now.addingTimeInterval(-$0 * 86_400)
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
