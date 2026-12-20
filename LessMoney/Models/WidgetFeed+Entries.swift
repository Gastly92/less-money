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
      updated: now,
      rows: made
    )
  }

  /// This feed as the last refresh left
  /// it, from what settings record
  /// (`SyncResult.key`'s value, and
  /// `timeKey`'s: when one last worked, 0
  /// for never). After one that failed
  /// it's marked so and dated when one
  /// last worked, whoever saves it, until
  /// a refresh works.
  func after(
    refresh result: String?,
    good time: Double
  ) -> Self {
    let last = result.flatMap(
      SyncResult.init(rawValue:)
    )
    guard last == .failed
      || last == .refused
    else { return self }
    let good = Date(
      timeIntervalSinceReferenceDate: time
    )
    return Self(
      isOn: isOn,
      updated: time > 0 ? good : updated,
      rows: rows,
      problem: .failed
    )
  }

  /// Whether `old`, if the widget still
  /// showed it, would show what this feed
  /// leaves out: any transaction when this
  /// is off, or payees and amounts when this
  /// hides them.
  func hidesMore(than old: Self?) -> Bool {
    guard let old, old.isOn,
      !old.rows.isEmpty
    else { return false }
    return !isOn
      || old.showsDetails && !showsDetails
  }

  /// Whether any row has a payee or amount.
  private var showsDetails: Bool {
    rows.contains {
      $0.payee != nil || $0.amountText != nil
    }
  }

  /// The setting set when a more private
  /// change couldn't be applied
  /// (`FeedWriter.Saved.exposed`).
  static let unsavedKey = "widgetUnsaved"
}
