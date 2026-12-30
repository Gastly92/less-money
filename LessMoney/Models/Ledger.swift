import Foundation

/// What the Transactions screen lists:
/// every transaction, newest first, or
/// those a filter keeps (`Filter`).
struct Ledger {
  /// The transactions listed, newest
  /// first.
  let entries: [Entry]
  /// What to say when none is listed.
  let note: String

  /// `all`, kept to what `filter` asks
  /// for, with days counted back from
  /// `now` in `calendar` and amounts read
  /// as `locale` writes them.
  init(
    entries all: [Entry],
    filter: Filter,
    now: Date,
    calendar: Calendar = .current,
    locale: Locale = .current
  ) {
    let days = filter.days(
      now: now, calendar: calendar
    )
    let sizes = filter.sizes(in: locale)
    let name = filter.text
      .trimmingCharacters(in: .whitespaces)
    let kept = all.filter { entry in
      let size = abs(entry.amount)
      let mine = filter.account == nil
        || entry.account === filter.account
      let named = name.isEmpty
        || entry.payee
        .localizedStandardContains(name)
      let checks = [
        mine,
        named,
        days.first.map {
          entry.date >= $0
        },
        days.end.map { entry.date < $0 },
        sizes.least.map { size >= $0 },
        sizes.most.map { size <= $0 },
        filter.counted.map {
          entry.counted == $0
        },
        filter.flow?
          .includes(entry.amount),
      ]
      return !checks.contains(false)
    }
    entries = Entry.newestFirst(kept)
    note = all.isEmpty
      ? String(localized: """
        No transactions yet. Link a bank \
        to see them here.
        """)
      : String(localized: """
        No transactions match. Try another \
        search or filter.
        """)
  }
}
