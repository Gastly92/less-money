import SwiftData

/// Plaid's categories: which list a bank's
/// rows have them from, and filling them in
/// for rows stored without.
extension Linked {
  /// Ends a bank's usual run: notes which
  /// list of categories its rows all have,
  /// if they do. If not, and the backend
  /// sends categories, a run to fill them
  /// in comes next, once a refresh.
  func note(
    _ parts: [BankPage],
    on bank: Bank,
    fromStart: Bool,
    staged: inout Syncing.Staged,
    into round: inout Syncing.Round
  ) {
    let named = Self.taxonomy(parts)
    if fromStart {
      bank.taxonomy = named
    } else if named != bank.taxonomy {
      bank.taxonomy = ""
    }
    guard bank.taxonomy.isEmpty,
      !named.isEmpty,
      !bank.cursor.isEmpty,
      staged.tried.insert(bank.itemID)
        .inserted
    else {
      return
    }
    staged.filling.insert(bank.itemID)
    round.more = true
  }

  /// The list of categories every page
  /// uses; empty if any names none or
  /// another.
  private static func taxonomy(
    _ parts: [BankPage]
  ) -> String {
    let named = Set(parts.map(\.taxonomy))
    return named.count == 1
      ? named.first ?? "" : ""
  }

  /// Ends a run from the beginning that
  /// fills in categories: sets them on the
  /// rows stored, and changes nothing else.
  /// What it leaves out may still exist,
  /// and what's new or removed comes with
  /// the bank's cursor, which stays. Unless
  /// it had Plaid's whole history, all with
  /// categories, a later refresh fills
  /// again.
  func fill(
    _ parts: [BankPage]
  ) {
    for page in parts
    where !page.taxonomy.isEmpty {
      for remote in page.changed {
        let entry = entries[remote.id]
        entry?.category = remote.category
        entry?.detail = remote.detail
      }
    }
    if let last = parts.last,
      last.complete {
      findBank(last.item).taxonomy =
        Self.taxonomy(parts)
    }
  }
}
