import Foundation

/// What the Home Screen widget shows,
/// written by the app into the App Group
/// they share. Narrow on purpose: the newest
/// sixteen transactions and only the fields
/// the widget draws, Net cash and the
/// month's totals. Of the accounts, only
/// the nicknames the user gave, by the
/// source's ID, never the banks' names.
/// With details hidden, it leaves out
/// payees, nicknames and every amount.
/// Compiled into the app and the widget.
struct WidgetFeed: Codable, Equatable,
  Sendable {
  /// One transaction as the widget shows
  /// it.
  struct Row: Codable, Equatable,
    Identifiable, Sendable {
    let id: String
    /// Nil when details are hidden.
    let payee: String?
    /// The amount as text (e.g. -42.18), so
    /// it stays exact through JSON. Nil when
    /// details are hidden.
    let amountText: String?
    let currency: String
    let date: Date
    let isPending: Bool
    /// Its account's nickname: nil with
    /// none, with details hidden, and in
    /// feeds saved before 0.12.0.
    var account: String?

    var amount: Decimal? {
      amountText.flatMap(
        WidgetFeed.decimal
      )
    }
  }

  /// Why the rows may be behind.
  enum Problem: String, Codable,
    Sendable {
    /// The last refresh failed: the rows
    /// are the last ones saved.
    case failed
    /// The last refresh worked, but Plaid
    /// is still getting a new bank's
    /// transactions.
    case preparing
  }

  /// Whether rows have payees and
  /// amounts.
  enum Detail: String, Codable, Sendable {
    case shown, hidden

    init(hides: Bool) {
      self = hides ? .hidden : .shown
    }
  }

  /// What the widget draws.
  enum Look: Equatable {
    /// Turned off in the app, or never
    /// written: no financial content.
    case off
    /// On, with no transactions.
    case empty
    /// On, with transactions; `stale` once
    /// the feed is older than `staleAfter`.
    case rows(stale: Bool)
  }

  /// The App Group the app and widget
  /// share.
  static let group =
    "group.com.gastly92.lessmoney"
  /// The widget's kind, for reloading it.
  static let kind = "RecentTransactions"
  /// How many transactions it keeps: the
  /// most the large widget shows, when
  /// its text is small enough for them
  /// to fit.
  static let limit = 16
  /// How many the medium widget shows.
  static let few = 3
  /// Older than this, it's out of date: a
  /// day.
  static let staleAfter: TimeInterval =
    86_400

  /// Whether the user turned the widget on.
  let isOn: Bool
  /// When the app last wrote it.
  var updated: Date
  let rows: [Row]
  /// Nil when all is well (and in feeds
  /// saved before 0.6.3).
  var problem: Problem?
  /// Whether payees and amounts are left
  /// out (nil in feeds saved before
  /// 0.7.5).
  var detail: Detail?
  /// Which saved token the rows are for:
  /// a made-up ID, new each time one is
  /// saved, never the token (nil with
  /// none, and in feeds saved before
  /// 0.7.5).
  var setup: String?
  /// Net cash, per currency: nil with
  /// details hidden, when a balance it
  /// comes from is missing, and in feeds
  /// saved before 0.11.0.
  var cash: [Money]?
  /// The month's totals, as the app last
  /// had them: nil as above. What the
  /// widget fetches itself has neither
  /// these nor Net cash.
  var month: Month?
  /// The accounts' nicknames, by the
  /// source's ID, for the rows the widget
  /// fetches itself: nil with details
  /// hidden, and in feeds saved before
  /// 0.12.0.
  var names: [String: String]?

  /// Whether this, fetched by the widget,
  /// may show in place of the app's
  /// feed: only with the widget on, for
  /// the same saved token, the same
  /// setting for details and the same
  /// nicknames.
  func fits(_ app: Self) -> Bool {
    app.isOn && setup != nil
      && setup == app.setup
      && hides == app.hides
      && names ?? [:] == app.names ?? [:]
  }

  /// Whether it leaves payees and amounts
  /// out. A feed that doesn't say does,
  /// unless a row shows one.
  var hides: Bool {
    if let detail {
      return detail == .hidden
    }
    return !rows.contains {
      $0.payee != nil || $0.amountText != nil
    }
  }

  /// Made-up transactions for the widget
  /// gallery's preview, as of `now`.
  static func sample(at now: Date) -> Self {
    let payees = [
      String(localized: "Corner Market"),
      String(localized: "City Transit"),
      String(localized: "Coffee Bar"),
      String(localized: "Bookshop"),
      String(localized: "Pharmacy"),
      String(localized: "Hardware Store"),
      String(localized: "Bakery"),
      String(localized: "Parking"),
      String(localized: "Florist"),
      String(localized: "Cinema"),
      String(localized: "Greengrocer"),
      String(localized: "Gym"),
      String(localized: "Laundromat"),
      String(localized: "Newsstand"),
      String(localized: "Deli"),
      String(localized: "Car Wash"),
    ]
    let amounts = [
      "-42.18", "-2.90", "-4.75",
      "-18.00", "-9.35", "-27.40",
      "-6.20", "-3.50", "-15.00",
      "-12.00", "-7.80", "-25.00",
      "-5.25", "-3.10", "-11.60",
      "-14.00",
    ]
    let made = zip(payees, amounts)
      .enumerated()
      .map { index, pair in
        Row(
          id: "\(index)",
          payee: pair.0,
          amountText: pair.1,
          currency: "USD",
          date: now,
          isPending: index == 0
        )
      }
    return Self(
      isOn: true,
      updated: now,
      rows: made,
      cash: [
        Money(
          currency: "USD",
          amount: "1250.00"
        ),
      ],
      month: sampleMonth(at: now)
    )
  }

  /// How many rows the widget may show,
  /// most first: it draws the first that
  /// fits. From `most`, or every row if
  /// there are fewer, down to one.
  func counts(upTo most: Int) -> [Int] {
    let top = min(most, rows.count)
    return (1...max(top, 1)).reversed()
  }

  /// What `feed` (nil: never written) looks
  /// like at `now`.
  static func look(
    of feed: Self?,
    now: Date
  ) -> Look {
    guard let feed, feed.isOn else {
      return .off
    }
    if feed.rows.isEmpty {
      return .empty
    }
    let age = now.timeIntervalSince(
      feed.updated
    )
    return .rows(stale: age > staleAfter)
  }

  /// When the widget should draw `feed`
  /// again on its own: now, and once more
  /// when it goes out of date.
  static func redraws(
    of feed: Self?,
    from now: Date
  ) -> [Date] {
    guard let feed,
      look(of: feed, now: now)
        == .rows(stale: false)
    else { return [now] }
    let stale = feed.updated
      + staleAfter + 1
    return [now, stale]
  }
}
