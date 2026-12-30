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
  }

  /// Each bank's cursor to send back: a
  /// staged run's newest, else the stored
  /// one. A bank with none starts from the
  /// beginning, so it's left out; so does
  /// one whose transactions came before
  /// categories did (`startsOver`).
  static func cursors(
    in context: ModelContext,
    staged: Staged = Staged()
  ) throws -> [String: String] {
    let banks = try context.fetch(
      FetchDescriptor<Bank>()
    )
    var found: [String: String] = [:]
    for bank in banks
    where !bank.startsOver {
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
  /// their accounts. Days are placed in
  /// `calendar`.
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
    try context.save()
    return round
  }
}

private extension Bank {
  /// Whether its next sync starts from the
  /// beginning.
  var startsOver: Bool {
    cursor.isEmpty || taxonomy.isEmpty
  }
}

/// The stored Plaid data, by the source's
/// IDs, while a reply is stored.
@MainActor
private final class Linked {
  private let context: ModelContext
  private let now: Date
  private let calendar: Calendar
  private var banks: [String: Bank]
  private var accounts: [String: Account]
  private var entries: [String: Entry]

  init(
    _ context: ModelContext,
    now: Date,
    calendar: Calendar
  ) throws {
    self.context = context
    self.now = now
    self.calendar = calendar
    let stored = try context.fetch(
      FetchDescriptor<Bank>()
    )
    let plaid = try context.fetch(
      FetchDescriptor<Account>()
    )
    .filter { $0.source == .plaid }
    banks = Self.byID(stored, \.itemID)
    accounts = Self.byID(plaid, \.sourceID)
    entries = Self.byID(
      plaid.flatMap { $0.entries ?? [] },
      \.sourceID
    )
  }

  /// `models` by `id`; the first of any
  /// with the same one.
  private static func byID<Model>(
    _ models: [Model],
    _ id: KeyPath<Model, String>
  ) -> [String: Model] {
    Dictionary(
      models.map { ($0[keyPath: id], $0) }
    ) { first, _ in first }
  }

  /// Deletes the banks, accounts and
  /// transactions of banks not `listed`.
  func keep(_ listed: Set<String>) {
    for account in accounts.values
    where !listed.contains(account.bankID) {
      for entry in account.entries ?? [] {
        entries[entry.sourceID] = nil
        context.delete(entry)
      }
      accounts[account.sourceID] = nil
      context.delete(account)
    }
    for bank in banks.values
    where !listed.contains(bank.itemID) {
      banks[bank.itemID] = nil
      context.delete(bank)
    }
  }

  /// Takes one bank's page: stages it if
  /// its run goes on, or stores the run
  /// with it. A run that must start again,
  /// or can't go on, is dropped. Notes in
  /// `round` what's left to do.
  func take(
    _ page: BankPage,
    staged: inout Syncing.Staged,
    into round: inout Syncing.Round
  ) {
    let run = staged.pages.removeValue(
      forKey: page.item
    ) ?? []
    switch page.outcome {
    case .changes where page.more:
      staged.pages[page.item] = run + [page]
      round.more = true
    case .changes:
      let bank = findBank(page.item)
      let parts = run + [page]
      for part in parts {
        store(part)
      }
      close(page)
      if bank.startsOver {
        prune(page, sent: parts)
        // The first page's: a backend
        // updated midway sent the earlier
        // ones without categories.
        bank.taxonomy = parts[0].taxonomy
      }
      bank.cursor = page.cursor
      bank.needsSignIn = false
      round.preparing = round.preparing
        || page.preparing
    case .signIn:
      findBank(page.item).needsSignIn = true
    case .restart:
      round.more = true
    case .unavailable:
      round.missed = true
    }
  }

  private func store(_ page: BankPage) {
    for remote in page.accounts {
      update(
        findAccount(remote.id),
        from: remote,
        bank: page.item
      )
    }
    for remote in page.changed {
      update(remote)
    }
    // A posted transaction takes its
    // pending one's place.
    let replaced = page.changed
      .compactMap(\.replaces)
    for id in page.removed + replaced {
      let gone = entries.removeValue(
        forKey: id
      )
      if let gone {
        context.delete(gone)
      }
    }
  }

  /// Marks closed the bank's accounts that
  /// `page`, which lists every open one,
  /// leaves out. Their transactions stay.
  private func close(_ page: BankPage) {
    let open = Set(page.accounts.map(\.id))
    for account in accounts.values
    where account.bankID == page.item
      && !open.contains(account.sourceID) {
      account.isClosed = true
    }
  }

  /// After a run from the beginning, whose
  /// pages are `sent`, deletes what the
  /// bank removed since the last sync: such
  /// a run doesn't say. Only on accounts
  /// still open (`page` lists them), and
  /// only a pending transaction or one
  /// later than the account's first sent:
  /// Plaid may keep less history than the
  /// phone.
  private func prune(
    _ page: BankPage,
    sent parts: [BankPage]
  ) {
    guard !page.preparing else {
      return
    }
    let sent = Set(
      parts.flatMap(\.changed).map(\.id)
    )
    for id in page.accounts.map(\.id) {
      let rows = entries.values.filter {
        $0.account?.sourceID == id
      }
      let start = rows
        .filter {
          sent.contains($0.sourceID)
        }
        .map(\.date)
        .min() ?? .distantFuture
      for row in rows
      where !sent.contains(row.sourceID)
        && (row.isPending
          || row.date > start) {
        entries[row.sourceID] = nil
        context.delete(row)
      }
    }
  }

  private func update(
    _ account: Account,
    from remote: SyncedAccount,
    bank: String
  ) {
    account.bankID = bank
    account.isClosed = false
    account.name = remote.name
    account.kindRaw = remote.kind.rawValue
    account.balance = remote.balance
    account.currency = remote.currency
      ?? account.currency
    account.asOf = now
  }

  /// Stores a transaction, unless its
  /// account is unknown.
  private func update(
    _ remote: SyncedEntry
  ) {
    guard let account =
      accounts[remote.account]
    else {
      return
    }
    let entry = findEntry(remote.id)
    entry.payee = remote.payee
    entry.amount = remote.amount
    entry.currency = remote.currency
      ?? account.currency
    entry.date = remote.day.date(
      in: calendar
    )
    entry.isPending = remote.isPending
    entry.category = remote.category
    entry.detail = remote.detail
    entry.account = account
  }

  private func findBank(
    _ id: String
  ) -> Bank {
    if let found = banks[id] {
      return found
    }
    let made = Bank(itemID: id)
    context.insert(made)
    banks[id] = made
    return made
  }

  private func findAccount(
    _ id: String
  ) -> Account {
    if let found = accounts[id] {
      return found
    }
    let made = Account(
      name: "",
      kind: .other,
      balance: nil,
      asOf: nil,
      source: .plaid
    )
    made.sourceID = id
    context.insert(made)
    accounts[id] = made
    return made
  }

  private func findEntry(
    _ id: String
  ) -> Entry {
    if let found = entries[id] {
      return found
    }
    let made = Entry(
      sourceID: id,
      payee: "",
      amount: 0,
      date: now
    )
    context.insert(made)
    entries[id] = made
    return made
  }
}
