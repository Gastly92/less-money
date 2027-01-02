import Foundation

/// What sort of account it is. The overview
/// sums accounts by kind (`Overview`).
enum AccountKind: String, CaseIterable {
  case checking, savings, credit, investment
  case loan, other

  /// The group's heading.
  var title: String {
    switch self {
    case .checking:
      String(localized: "Checking")
    case .savings:
      String(localized: "Savings")
    case .credit:
      String(localized: "Credit cards")
    case .investment:
      String(localized: "Investments")
    case .loan:
      String(localized: "Loans")
    case .other:
      String(localized: "Other accounts")
    }
  }
}

/// Where an account's data came from.
enum AccountSource: String {
  /// Made-up accounts 0.5.0 and earlier
  /// could save; this version leaves them
  /// to a reinstall.
  case sample
  /// A bank linked through Plaid: its
  /// Sandbox or, from 0.6.0, a real one.
  case plaid

  /// Shown under the account.
  var label: String {
    switch self {
    case .sample:
      String(localized: "Sample data")
    case .plaid:
      String(localized: "Plaid")
    }
  }
}

extension Account {
  var kind: AccountKind {
    AccountKind(rawValue: kindRaw)
      ?? .checking
  }

  var source: AccountSource {
    AccountSource(rawValue: sourceRaw)
      ?? .sample
  }

  /// The user's name for it, if it has
  /// one.
  var alias: String? {
    nickname.isEmpty ? nil : nickname
  }

  /// What it's called on screen: the
  /// nickname, or else the bank's name.
  var title: String {
    alias ?? name
  }

  /// The bank's name, when a nickname
  /// shows in its place.
  var given: String? {
    alias == nil ? nil : name
  }

  /// Nicknames it `text`, less the spaces
  /// around it (empty: the bank's name
  /// shows again), and saves. If that
  /// fails, puts the old one back, and
  /// nothing else: a sync's changes may
  /// be waiting in the same context.
  /// Whether it was saved.
  func rename(
    to text: String,
    save: () throws -> Void
  ) -> Bool {
    let old = nickname
    nickname = text.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    do {
      try save()
      return true
    } catch {
      nickname = old
      return false
    }
  }

  /// `accounts` by what they're called,
  /// then by the source's ID, so the
  /// order never changes.
  static func byTitle(
    _ accounts: [Account]
  ) -> [Account] {
    accounts.sorted {
      let order = $0.title
        .localizedStandardCompare($1.title)
      return order == .orderedSame
        ? $0.sourceID < $1.sourceID
        : order == .orderedAscending
    }
  }
}

/// A nickname as it's typed for one
/// account, and whether the last change
/// to it couldn't be saved: then the
/// account is still called what it was,
/// whatever happens to other accounts.
struct NicknameDraft {
  var text: String
  private(set) var isUnsaved: Bool

  /// `isUnsaved` is for pictures of a
  /// nickname that couldn't be saved.
  init(
    _ account: Account,
    isUnsaved: Bool = false
  ) {
    text = account.nickname
    self.isUnsaved = isUnsaved
  }

  /// Nicknames `account` what's typed
  /// (`Account.rename`).
  mutating func save(
    to account: Account,
    _ save: () throws -> Void
  ) {
    isUnsaved = !account.rename(
      to: text, save: save
    )
  }
}

extension Entry {
  /// `entries`, newest first. Ties (common:
  /// sources often give only a day) go by
  /// the source's ID, so the order never
  /// changes between launches.
  static func newestFirst(
    _ entries: [Entry]
  ) -> [Entry] {
    entries.sorted {
      $0.date == $1.date
        ? $0.sourceID < $1.sourceID
        : $0.date > $1.date
    }
  }
}
