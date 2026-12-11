import Foundation

/// What sort of account it is. The overview
/// groups accounts in this order.
enum AccountKind: String, CaseIterable {
  case checking, savings, credit, investment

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
    }
  }

  /// Whether its balance is money owed (a
  /// credit card's) rather than held.
  var isOwed: Bool {
    self == .credit
  }
}

/// Where an account's data came from.
enum AccountSource: String {
  /// Made-up accounts to try the app with.
  case sample

  /// Shown under the account.
  var label: String {
    String(localized: "Sample data")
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
