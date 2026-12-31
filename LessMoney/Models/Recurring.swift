import Foundation

/// What the Recurring screen shows: money
/// in and out that repeats, found in the
/// stored transactions, and when each is
/// expected next. The same name, amount and
/// currency, on at least three days a
/// steady time apart (`Cadence`). What
/// counts as Ignored (`Counted`), such as
/// moves between the user's own accounts,
/// is left out.
struct Recurring {
  /// Something that repeats.
  struct Item: Identifiable {
    let id: String
    let payee: String
    let amount: Decimal
    let currency: String
    let cadence: Cadence
    /// The day of the latest one.
    let last: Date
    /// The day after it one is expected.
    let next: Date
  }

  /// One that is expected.
  struct Due: Identifiable {
    let id: String
    let item: Item
    let date: Date
    /// Its day passed without it.
    let isLate: Bool
  }

  /// What has to match.
  private struct Key: Hashable {
    let payee: String
    let amount: Decimal
    let currency: String

    var id: String {
      "\(payee) \(amount) \(currency)"
    }

    init(_ entry: Entry) {
      payee = entry.payee.lowercased()
      amount = entry.amount
      currency = entry.currency
    }
  }

  /// How many it takes to call something
  /// recurring.
  static let least = 3
  /// How many days ahead `upcoming` looks.
  static let ahead = 30

  /// Still repeating, by name.
  let active: [Item]
  /// Those whose next one is well overdue
  /// in what's saved, so may have stopped,
  /// the latest to stop first.
  let stopped: [Item]
  /// Every one expected in the next days,
  /// soonest first, and any that is late.
  let upcoming: [Due]

  init(
    entries: [Entry],
    now: Date,
    calendar: Calendar = .current
  ) {
    let today = calendar.startOfDay(for: now)
    let groups = Dictionary(
      grouping: entries.filter {
        $0.counted != .ignored
      },
      by: Key.init
    )
    let items = groups.compactMap {
      Self.item($0, $1, calendar)
    }
    .sorted { $0.id < $1.id }
    active = items.filter {
      !Self.isOver($0, today, calendar)
    }
    stopped = items.filter {
      Self.isOver($0, today, calendar)
    }
    .sorted { $0.last > $1.last }
    upcoming = active.flatMap {
      Self.due($0, today, calendar)
    }
    .sorted {
      $0.date == $1.date
        ? $0.id < $1.id
        : $0.date < $1.date
    }
  }

  /// What repeats in `entries`, which share
  /// `key`, if they do: the latest ones a
  /// steady time apart, enough of them, and
  /// most of all there are, so a shop
  /// visited at random isn't one.
  private static func item(
    _ key: Key,
    _ entries: [Entry],
    _ calendar: Calendar
  ) -> Item? {
    let latest = Entry.newestFirst(entries)
    let days = Set(
      latest.map {
        calendar.startOfDay(for: $0.date)
      }
    )
    .sorted(by: >)
    let gaps = zip(days, days.dropFirst())
      .map { later, earlier in
        calendar.dateComponents(
          [.day], from: earlier, to: later
        )
        .day ?? 0
      }
    let cadence = Cadence.allCases.first {
      $0.gap.contains(gaps.first ?? 0)
    }
    guard let cadence else {
      return nil
    }
    let run = 1 + gaps.prefix {
      cadence.gap.contains($0)
    }
    .count
    guard
      run >= least, run * 2 > days.count
    else {
      return nil
    }
    return Item(
      id: key.id,
      payee: latest[0].payee,
      amount: key.amount,
      currency: key.currency,
      cadence: cadence,
      last: days[0],
      next: cadence.date(
        1, after: days[0], calendar: calendar
      )
    )
  }

  /// The next one is too long overdue.
  private static func isOver(
    _ item: Item,
    _ today: Date,
    _ calendar: Calendar
  ) -> Bool {
    let end = calendar.date(
      byAdding: .day,
      value: item.cadence.grace,
      to: item.next
    ) ?? item.next
    return today > end
  }

  /// Each time `item` is expected up to the
  /// last day `upcoming` looks at.
  private static func due(
    _ item: Item,
    _ today: Date,
    _ calendar: Calendar
  ) -> [Due] {
    let end = calendar.date(
      byAdding: .day, value: ahead, to: today
    ) ?? today
    return (1...ahead).map { times in
      (
        times,
        item.cadence.date(
          times,
          after: item.last,
          calendar: calendar
        )
      )
    }
    .prefix { $1 <= end }
    .map { times, date in
      Due(
        id: "\(item.id) \(times)",
        item: item,
        date: date,
        isLate: date < today
      )
    }
  }
}
