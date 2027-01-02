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
  /// `limit` of them, with Net cash of
  /// `accounts` and the totals of the month
  /// `day` is in (`now`'s, if not given).
  /// Without payees, nicknames and any
  /// amount when `hidesDetails`, and with
  /// nothing at all when off.
  static func make(
    from entries: [Entry],
    isOn: Bool,
    hidesDetails: Bool,
    now: Date,
    accounts: [Account] = [],
    day: Date? = nil
  ) -> Self {
    let sums = isOn && !hidesDetails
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
          isPending: entry.isPending,
          account: hidesDetails
            ? nil : entry.account?.alias
        )
      }
    return Self(
      isOn: isOn,
      updated: now,
      rows: made,
      detail: Detail(hides: hidesDetails),
      cash: sums ? cash(of: accounts) : nil,
      month: sums
        ? month(of: entries, at: day ?? now)
        : nil,
      names: sums ? names(of: accounts) : nil
    )
  }

  /// The nicknames of `accounts` that
  /// have one, by the source's ID.
  static func names(
    of accounts: [Account]
  ) -> [String: String] {
    Dictionary(
      accounts.compactMap { account in
        account.alias.map {
          (account.sourceID, $0)
        }
      }
    ) { first, _ in first }
  }

  /// This feed as the last refresh left
  /// it, from what settings record
  /// (`SyncResult.key`'s value, and
  /// `doneKey`'s: when one last got every
  /// bank up to date, 0 for never). It's
  /// dated then, whoever saves it and
  /// whenever, so only a finished refresh
  /// makes it newer; after one that
  /// failed, or that found Plaid still
  /// getting a bank's transactions, it's
  /// marked so too. With no refresh on
  /// record it stays as made.
  func after(
    refresh result: String?,
    good time: Double
  ) -> Self {
    let marks: [SyncResult: Problem] = [
      .failed: .failed,
      .refused: .failed,
      .preparing: .preparing,
    ]
    guard let last = result.flatMap(
      SyncResult.init(rawValue:)
    ) else { return self }
    let good = Date(
      timeIntervalSinceReferenceDate: time
    )
    var next = self
    next.updated = time > 0 ? good : updated
    next.problem = marks[last]
    return next
  }

  /// The setting that names the saved
  /// token with a made-up ID
  /// (`WidgetFeed.setup`), kept by
  /// `Refresher`.
  static let setupKey = "pairingSetup"

  /// This feed as for the saved token
  /// `setup` names (nil or empty: none).
  func tagged(_ setup: String?) -> Self {
    var next = self
    next.setup = setup?.isEmpty == false
      ? setup : nil
    return next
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

  /// Whether this asks for less to show
  /// than `old` allows, whatever rows
  /// either has: off where `old` is on,
  /// or hiding details `old` shows. The
  /// widget fetches rows itself under the
  /// saved feed's settings, so a change
  /// like this that can't be saved must
  /// not leave `old` in place.
  func tightens(_ old: Self?) -> Bool {
    guard let old, old.isOn else {
      return false
    }
    return !isOn || hides && !old.hides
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
