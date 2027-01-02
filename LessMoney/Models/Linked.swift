import Foundation
import SwiftData

/// The stored Plaid data, by the source's
/// IDs, while a reply is stored.
@MainActor
final class Linked {
  private let context: ModelContext
  private let now: Date
  private let calendar: Calendar
  private var banks: [String: Bank]
  private var accounts: [String: Account]
  private(set) var entries:
    [String: Entry]
  /// How the user chose to count the ones
  /// deleted, by their IDs.
  private var choices: [String: String] = [:]
  /// The nicknames of accounts deleted
  /// with their bank, by `Self.key`:
  /// empty where two had the same.
  var nicknames: [String: String] = [:]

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

  /// What tells a bank's account linked
  /// again from the one removed: the
  /// bank's name for it and its kind.
  private static func key(
    _ account: Account
  ) -> String {
    "\(account.kindRaw) \(account.name)"
  }

  /// Deletes the banks, accounts and
  /// transactions of banks not `listed`,
  /// noting the accounts' nicknames for
  /// any linked again.
  func keep(_ listed: Set<String>) {
    for account in accounts.values
    where !listed.contains(account.bankID) {
      if let alias = account.alias {
        let key = Self.key(account)
        nicknames[key] =
          nicknames[key] == nil ? alias : ""
      }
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
    case .changes
      where staged.filling
        .contains(page.item):
      staged.filling.remove(page.item)
      fill(run + [page])
    case .changes:
      let parts = run + [page]
      let bank = findBank(page.item)
      let fromStart = bank.cursor.isEmpty
      for part in parts {
        store(part)
      }
      close(page)
      bank.cursor = page.cursor
      bank.needsSignIn = false
      round.preparing = round.preparing
        || page.preparing
      note(
        parts,
        on: bank,
        fromStart: fromStart,
        staged: &staged,
        into: &round
      )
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
      update(
        remote,
        named: !page.taxonomy.isEmpty
      )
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
        choices[id] = gone.countAsRaw
        context.delete(gone)
      }
    }
    // And how the user chose to count it.
    // An earlier page may have removed
    // the pending one.
    for remote in page.changed {
      let entry = entries[remote.id]
      if entry?.countAsRaw == nil,
        let id = remote.replaces {
        entry?.countAsRaw = choices[id]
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

  private func update(
    _ account: Account,
    from remote: SyncedAccount,
    bank: String
  ) {
    account.bankID = bank
    account.isClosed = false
    account.name = remote.name
    account.kindRaw = remote.kind.rawValue
    // A bank removed and linked again
    // gives its accounts new IDs.
    if account.asOf == nil,
      let old = nicknames.removeValue(
        forKey: Self.key(account)
      ) {
      account.nickname = old
    }
    account.balance = remote.balance
    account.currency = remote.currency
      ?? account.currency
    account.asOf = now
  }

  /// Stores a transaction, unless its
  /// account is unknown. Its categories
  /// stay as they were unless `named`: an
  /// older backend sends none.
  private func update(
    _ remote: SyncedEntry,
    named: Bool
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
    if named {
      entry.category = remote.category
      entry.detail = remote.detail
    }
    entry.account = account
  }

  func findBank(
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
