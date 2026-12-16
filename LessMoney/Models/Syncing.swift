import Foundation
import SwiftData

/// Stores sync replies (`SyncReply`): each
/// linked bank's accounts and transactions,
/// and where its next sync starts. A page's
/// changes and its cursor are saved
/// together, so a cursor never gets ahead
/// of what's stored. Changes are matched by
/// the source's IDs, only among Plaid's
/// accounts, so a page stored twice adds
/// nothing twice.
@MainActor
enum Syncing {
  /// What storing a reply found.
  struct Round: Equatable {
    /// A bank has more pages, or must start
    /// its run of pages again.
    var more = false
    /// A bank couldn't be reached.
    var missed = false
  }

  /// Each bank's cursor to send back. A
  /// bank with none starts from the
  /// beginning, so it's left out.
  static func cursors(
    in context: ModelContext
  ) throws -> [String: String] {
    let banks = try context.fetch(
      FetchDescriptor<Bank>()
    )
    var found: [String: String] = [:]
    for bank in banks
    where !bank.cursor.isEmpty {
      found[bank.itemID] = bank.cursor
    }
    return found
  }

  /// Stores `reply`, and deletes banks it
  /// no longer lists (removed on the setup
  /// page) with their accounts. Days are
  /// placed in `calendar`.
  static func apply(
    _ reply: SyncReply,
    in context: ModelContext,
    now: Date,
    calendar: Calendar = .current
  ) throws -> Round {
    let linked = try Linked(
      context,
      now: now,
      calendar: calendar
    )
    linked.keep(Set(reply.items.map(\.item)))
    var round = Round()
    for page in reply.items {
      linked.take(page, into: &round)
    }
    try context.save()
    return round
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
    let banks = try context.fetch(
      FetchDescriptor<Bank>()
    )
    let accounts = try context.fetch(
      FetchDescriptor<Account>()
    )
    .filter { $0.source == .plaid }
    let entries = accounts.flatMap {
      $0.entries ?? []
    }
    self.banks = Self.byID(banks, \.itemID)
    self.accounts = Self.byID(
      accounts, \.sourceID
    )
    self.entries = Self.byID(
      entries, \.sourceID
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

  /// Stores one bank's page, noting in
  /// `round` what's left to do.
  func take(
    _ page: BankPage,
    into round: inout Syncing.Round
  ) {
    let bank = findBank(page.item)
    switch page.outcome {
    case .changes:
      store(page, in: bank)
      round.more = round.more || page.more
    case .signIn:
      bank.needsSignIn = true
    case .restart:
      bank.cursor = bank.roundStart
      round.more = true
    case .unavailable:
      round.missed = true
    }
  }

  private func store(
    _ page: BankPage,
    in bank: Bank
  ) {
    for remote in page.accounts {
      update(
        findAccount(remote.id),
        from: remote,
        bank: bank.itemID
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
    bank.cursor = page.cursor
    if !page.more {
      bank.roundStart = page.cursor
    }
    bank.needsSignIn = false
  }

  private func update(
    _ account: Account,
    from remote: SyncedAccount,
    bank: String
  ) {
    account.bankID = bank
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
