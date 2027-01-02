import Foundation

/// The backend's answer to `POST
/// /api/recent`: the newest transactions
/// across every linked bank, newest
/// first, with only what the widget
/// shows.
struct RecentReply: Decodable {
  /// One bank: `error` says why its
  /// transactions are missing.
  struct Item: Decodable {
    let error: String?
  }

  /// One transaction.
  struct Line: Decodable {
    let payee: String
    /// As text (e.g. -42.18), money out
    /// negative.
    let amount: String
    let currency: String?
    /// "yyyy-mm-dd".
    let date: String
    let pending: Bool
    /// Its account's ID (nil from a
    /// backend before 0.12.0).
    let account: String?

    /// As a row of the feed, with its
    /// account's nickname if `names` has
    /// one; nil without a currency or a
    /// date that reads.
    func row(
      id: Int,
      names: [String: String]?,
      calendar: Calendar
    ) -> WidgetFeed.Row? {
      let hides = names == nil
      let parts = date
        .split(separator: "-")
        .compactMap { Int($0) }
      guard parts.count == 3,
        let currency,
        let noon = calendar.date(
          from: DateComponents(
            year: parts[0],
            month: parts[1],
            day: parts[2],
            hour: 12
          )
        )
      else { return nil }
      return WidgetFeed.Row(
        id: "\(id)",
        payee: hides ? nil : payee,
        amountText: hides ? nil : amount,
        currency: currency,
        date: noon,
        isPending: pending,
        account: account.flatMap {
          names?[$0]
        }
      )
    }
  }

  let items: [Item]
  let transactions: [Line]

  /// Whether every bank answered. If not,
  /// the rows lack a bank's transactions,
  /// so the widget keeps what it has.
  var isWhole: Bool {
    items.allSatisfy { $0.error == nil }
  }

  /// The feed's rows, with the accounts'
  /// nicknames from `names`, or without
  /// payees, nicknames and amounts when
  /// it's nil: details are hidden. Each
  /// is dated noon that day in
  /// `calendar`, as the app's are. One
  /// without a currency or a date that
  /// reads is left out.
  func rows(
    names: [String: String]?,
    calendar: Calendar
  ) -> [WidgetFeed.Row] {
    let made = transactions.enumerated()
      .compactMap { index, line in
        line.row(
          id: index,
          names: names,
          calendar: calendar
        )
      }
    return Array(
      made.prefix(WidgetFeed.limit)
    )
  }
}
