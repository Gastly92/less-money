import Foundation

/// What the overview shows, worked out from
/// the accounts: a summary by kind with
/// Net cash, and the latest transactions.
struct Overview {
  /// One currency's sum. Amounts in
  /// different currencies are never added
  /// together: that needs exchange rates
  /// (a conversion policy) the app doesn't
  /// have.
  struct Sum: Identifiable {
    let currency: String
    let amount: Decimal

    var id: String { currency }
  }

  /// One kind's accounts and the sum of
  /// their balances, by currency code, A
  /// to Z. Empty when none has a balance.
  struct Group: Identifiable {
    let kind: AccountKind
    let accounts: [Account]
    let sums: [Sum]
    /// Whether a balance in the sums is
    /// out of date (`isStale`).
    let isStale: Bool

    var id: AccountKind { kind }
  }

  /// Kinds shown together.
  struct Block: Identifiable {
    /// Its place in `layout`.
    let id: Int
    /// Its kinds with accounts.
    let groups: [Group]
    /// Checking minus what's owed on
    /// credit cards, by currency code, A
    /// to Z: in the block with those
    /// kinds, nil in the others. Empty
    /// when no such account has a balance.
    let netCash: [Sum]?

    /// Whether a balance in any of its
    /// sums, so in Net cash, is out of
    /// date.
    var isStale: Bool {
      groups.contains(where: \.isStale)
    }
  }

  /// A balance older than this is out of
  /// date: three days.
  static let staleAfter: TimeInterval =
    3 * 86_400
  /// How many transactions Recent activity
  /// shows.
  static let recentCount = 3
  /// The kinds of each block, in order.
  /// The first one's make up Net cash.
  private static let layout:
    [[AccountKind]] = [
      [.checking, .credit],
      [.savings, .investment],
      [.loan],
      [.other],
    ]

  /// The blocks with accounts, in order.
  let blocks: [Block]
  /// Accounts with no balance, left out of
  /// the sums.
  let missing: Int
  /// The newest transactions, across all
  /// accounts.
  let recent: [Entry]
  /// How many currencies the balances are
  /// in.
  private let currencies: Int

  /// Closed accounts show in no group or
  /// sum, but their transactions do.
  /// `now` tells which balances are out
  /// of date.
  init(accounts all: [Account], now: Date) {
    let accounts = all.filter {
      !$0.isClosed
    }
    blocks = Self.blocks(
      of: accounts, now: now
    )
    missing = accounts.count {
      $0.balance == nil
    }
    let held = accounts.filter {
      $0.balance != nil
    }
    currencies = Set(held.map(\.currency))
      .count
    let entries = all.flatMap {
      $0.entries ?? []
    }
    recent = Array(
      Entry.newestFirst(entries)
        .prefix(Self.recentCount)
    )
  }

  /// What to know about the sums: which
  /// accounts they leave out, and that
  /// currencies stay apart.
  var notes: [String] {
    var found: [String] = []
    if missing > 0 {
      found.append(Self.missingNote(missing))
    }
    if currencies > 1 {
      found.append(String(localized: """
        Sums are kept per currency, never \
        converted.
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

  /// Says how many accounts the sums
  /// leave out.
  private static func missingNote(
    _ count: Int
  ) -> String {
    String(localized: """
      \(count) accounts have no balance, \
      so the sums leave them out.
      """)
  }

  /// The blocks that have accounts.
  private static func blocks(
    of accounts: [Account],
    now: Date
  ) -> [Block] {
    var found: [Block] = []
    let rows = layout.enumerated()
    for (place, kinds) in rows {
      let groups = kinds.compactMap {
        group($0, of: accounts, now: now)
      }
      if groups.isEmpty {
        continue
      }
      let block = Block(
        id: place,
        groups: groups,
        netCash: place == 0
          ? netCash(of: accounts) : nil
      )
      found.append(block)
    }
    return found
  }

  /// `kind`'s accounts with their sums,
  /// or nil without any.
  private static func group(
    _ kind: AccountKind,
    of accounts: [Account],
    now: Date
  ) -> Group? {
    let some = accounts.filter {
      $0.kind == kind
    }
    if some.isEmpty {
      return nil
    }
    var sums: [String: Decimal] = [:]
    add(some, to: &sums, times: 1)
    // An account with no balance is in
    // no sum, however old.
    let isStale = some.contains {
      $0.balance != nil
        && Self.isStale($0.asOf, now: now)
    }
    return Group(
      kind: kind,
      accounts: some,
      sums: sorted(sums),
      isStale: isStale
    )
  }

  /// Checking minus credit cards: plain
  /// subtraction, per currency.
  private static func netCash(
    of accounts: [Account]
  ) -> [Sum] {
    var sums: [String: Decimal] = [:]
    let cash = accounts.filter {
      $0.kind == .checking
    }
    let cards = accounts.filter {
      $0.kind == .credit
    }
    add(cash, to: &sums, times: 1)
    add(cards, to: &sums, times: -1)
    return sorted(sums)
  }

  /// Adds each balance, times `sign`, to
  /// its currency's sum.
  private static func add(
    _ accounts: [Account],
    to sums: inout [String: Decimal],
    times sign: Decimal
  ) {
    for account in accounts {
      guard let balance = account.balance
      else { continue }
      sums[account.currency, default: 0]
        += balance * sign
    }
  }

  /// By currency code, A to Z.
  private static func sorted(
    _ sums: [String: Decimal]
  ) -> [Sum] {
    sums.keys.sorted().map {
      Sum(
        currency: $0,
        amount: sums[$0] ?? 0
      )
    }
  }
}
