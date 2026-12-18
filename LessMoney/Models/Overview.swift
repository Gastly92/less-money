import Foundation

/// What the overview shows, worked out from
/// the accounts: them by kind, totals per
/// currency, and the latest transactions.
struct Overview {
  /// One kind's accounts.
  struct Group: Identifiable {
    let kind: AccountKind
    let accounts: [Account]

    var id: AccountKind { kind }
  }

  /// One currency's totals. Amounts in
  /// different currencies are never added
  /// together: that needs exchange rates
  /// (a conversion policy) the app doesn't
  /// have.
  struct Total: Identifiable {
    let currency: String
    /// Held: checking, savings,
    /// investments and other accounts.
    var assets: Decimal = 0
    /// Owed on credit cards and loans,
    /// never counted as held.
    var owed: Decimal = 0

    var net: Decimal { assets - owed }
    var id: String { currency }
  }

  /// A balance older than this is out of
  /// date: three days.
  static let staleAfter: TimeInterval =
    3 * 86_400
  /// How many transactions Recent activity
  /// shows.
  static let recentCount = 3

  /// Kinds with accounts, in `AccountKind`
  /// order.
  let groups: [Group]
  /// By currency code, A to Z.
  let totals: [Total]
  /// Accounts with no balance, left out of
  /// the totals.
  let missing: Int
  /// The newest transactions, across all
  /// accounts.
  let recent: [Entry]

  /// Closed accounts show in no group or
  /// total, but their transactions do.
  init(accounts all: [Account]) {
    let accounts = all.filter {
      !$0.isClosed
    }
    groups = AccountKind.allCases
      .compactMap { kind in
        let some = accounts.filter {
          $0.kind == kind
        }
        return some.isEmpty ? nil
          : Group(kind: kind, accounts: some)
      }
    totals = Self.totals(of: accounts)
    missing = accounts.count {
      $0.balance == nil
    }
    let entries = all.flatMap {
      $0.entries ?? []
    }
    recent = Array(
      Entry.newestFirst(entries)
        .prefix(Self.recentCount)
    )
  }

  /// What to know about the totals: which
  /// accounts they leave out, and that
  /// currencies stay apart.
  var notes: [String] {
    var found: [String] = []
    if missing > 0 {
      found.append(Self.missingNote(missing))
    }
    if totals.count > 1 {
      found.append(String(localized: """
        Totals are kept per currency, \
        never converted.
        """))
    }
    return found
  }

  /// Whether a balance as of `asOf` is out
  /// of date at `now`. One with no date
  /// isn't: it has no balance to be old.
  static func isStale(
    _ asOf: Date?,
    now: Date
  ) -> Bool {
    guard let asOf else {
      return false
    }
    let age = now.timeIntervalSince(asOf)
    return age > staleAfter
  }

  /// Says how many accounts the totals
  /// leave out.
  private static func missingNote(
    _ count: Int
  ) -> String {
    String(localized: """
      \(count) accounts have no balance, \
      so the totals leave them out.
      """)
  }

  /// Each currency's held and owed sums.
  private static func totals(
    of accounts: [Account]
  ) -> [Total] {
    var sums: [String: Total] = [:]
    for account in accounts {
      guard let balance = account.balance
      else { continue }
      let code = account.currency
      var sum = sums[code]
        ?? Total(currency: code)
      if account.kind.isOwed {
        sum.owed += balance
      } else {
        sum.assets += balance
      }
      sums[code] = sum
    }
    return sums.values.sorted {
      $0.currency < $1.currency
    }
  }
}
