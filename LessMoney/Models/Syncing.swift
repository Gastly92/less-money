import Foundation
import SwiftData

/// Stores sync replies (`SyncReply`): each
/// linked bank's accounts and transactions,
/// and where its next sync starts. Plaid's
/// changes count only once a run of pages
/// ends, so a run's pages wait in `Staged`
/// and are stored with the run's last
/// cursor in one save: a run cut short or
/// started again leaves nothing behind.
/// Changes are matched by the source's IDs,
/// only among Plaid's accounts, so a page
/// stored twice adds nothing twice.
@MainActor
enum Syncing {
  /// What storing a reply found.
  struct Round: Equatable {
    /// A bank's run of pages isn't over:
    /// it has more pages, or must start
    /// again.
    var more = false
    /// A bank couldn't be reached.
    var missed = false
    /// Plaid hasn't got a bank's
    /// transactions yet.
    var preparing = false
  }

  /// The pages of runs not over yet, by
  /// Plaid Item, kept for one refresh.
  struct Staged {
    var pages: [String: [BankPage]] = [:]
    /// Banks whose run under way starts
    /// from the beginning only to fill in
    /// categories.
    var filling: Set<String> = []
    /// Banks this refresh began to fill:
    /// each only once.
    var tried: Set<String> = []
    /// The nicknames of accounts whose
    /// bank was removed, for the same
    /// accounts if it's linked again
    /// (`Linked.nicknames`).
    var nicknames: [String: String] = [:]
  }

  /// Each bank's cursor to send back: a
  /// staged run's newest, else the stored
  /// one. A bank with none starts from the
  /// beginning, so it's left out; so does
  /// one filling in categories.
  static func cursors(
    in context: ModelContext,
    staged: Staged = Staged()
  ) throws -> [String: String] {
    let banks = try context.fetch(
      FetchDescriptor<Bank>()
    )
    var found: [String: String] = [:]
    for bank in banks
    where !bank.cursor.isEmpty
      && !staged.filling
        .contains(bank.itemID) {
      found[bank.itemID] = bank.cursor
    }
    for (item, pages) in staged.pages {
      found[item] = pages.last?.cursor
    }
    return found
  }

  /// Stores the runs `reply` ends, stages
  /// the pages of runs it doesn't, and
  /// deletes banks it no longer lists
  /// (removed on the setup page) with
  /// their accounts. An account of a bank
  /// linked again in the same refresh,
  /// told by the bank's name for it and
  /// its kind, keeps its nickname. Days
  /// are placed in `calendar`.
  static func apply(
    _ reply: SyncReply,
    staged: inout Staged,
    in context: ModelContext,
    now: Date,
    calendar: Calendar = .current
  ) throws -> Round {
    let linked = try Linked(
      context,
      now: now,
      calendar: calendar
    )
    let listed = Set(reply.items.map(\.item))
    linked.nicknames = staged.nicknames
    linked.keep(listed)
    staged.pages = staged.pages.filter {
      listed.contains($0.key)
    }
    var round = Round()
    for page in reply.items {
      linked.take(
        page, staged: &staged, into: &round
      )
    }
    staged.nicknames = linked.nicknames
    try context.save()
    return round
  }
}
