import Foundation

/// The widget's feed made from stored
/// transactions (the app's side; the widget
/// only reads it).
extension WidgetFeed {
  /// The setting that turns the widget on
  /// (off by default: no financial content
  /// until asked).
  static let onKey = "widgetOn"
  /// The setting that leaves payees and
  /// amounts out.
  static let hidesKey = "widgetHidesDetails"

  /// The feed for `entries`: the newest
  /// `limit` of them, without payees and
  /// amounts when `hidesDetails`, and none
  /// at all when off.
  static func make(
    from entries: [Entry],
    isOn: Bool,
    hidesDetails: Bool,
    now: Date
  ) -> Self {
    let newest = isOn
      ? Entry.newestFirst(entries)
        .prefix(limit) : []
    let made = newest.enumerated()
      .map { index, entry in
        Row(
          id: "\(index)",
          payee: hidesDetails
            ? nil : entry.payee,
          amountText: hidesDetails
            ? nil : "\(entry.amount)",
          currency: entry.currency,
          date: entry.date,
          isPending: entry.isPending
        )
      }
    return Self(
      isOn: isOn,
      hidesDetails: hidesDetails,
      updated: now,
      rows: made
    )
  }
}
