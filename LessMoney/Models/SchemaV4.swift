import Foundation
import SwiftData

/// Accounts, their transactions, and the
/// banks linked through Plaid with where
/// each one's sync stands; accounts a bank
/// no longer lists are kept as closed.
/// Frozen from its first release on: to
/// change a stored model, copy these into
/// a `SchemaV5` (the new shape), point the
/// aliases in `Schema.swift` at it, add it
/// and a V4 → V5 stage to `Migrations`,
/// and keep the tests that older stores
/// open (`StoreTests`).
///
/// Follows CloudKit's rules so iCloud sync
/// can be added later without a migration:
/// every property has a default,
/// relationships are optional with an
/// inverse, and nothing is unique.
enum SchemaV4: VersionedSchema {
  static var versionIdentifier:
    Schema.Version {
    Schema.Version(4, 0, 0)
  }

  static var models:
    [any PersistentModel.Type] {
    [Account.self, Entry.self, Bank.self]
  }
}

extension SchemaV4 {
  /// One account at a bank, card issuer or
  /// broker, linked through Plaid (or
  /// sample data an earlier version saved).
  @Model
  final class Account {
    var name: String = ""
    /// An `AccountKind`.
    var kindRaw: String = "checking"
    /// An ISO 4217 code, e.g. USD.
    var currency: String = "USD"
    /// What the account holds, or for a
    /// credit card or loan what's owed. Nil
    /// when the source gave none.
    var balance: Decimal?
    /// When the source last reported the
    /// balance.
    var asOf: Date?
    /// An `AccountSource`.
    var sourceRaw: String = "sample"
    /// The source's own ID for it, unique
    /// only within that source. Empty for
    /// sample accounts.
    var sourceID: String = ""
    /// The `Bank` it came from (its
    /// `itemID`). Empty for sample accounts.
    var bankID: String = ""
    /// The bank no longer lists it: shown
    /// in no balance or total, its
    /// transactions kept.
    var isClosed = false
    @Relationship(
      deleteRule: .cascade,
      inverse: \Entry.account
    )
    var entries: [Entry]? = []

    init(
      name: String,
      kind: AccountKind,
      balance: Decimal?,
      asOf: Date?,
      currency: String = "USD",
      source: AccountSource = .sample
    ) {
      self.name = name
      kindRaw = kind.rawValue
      self.currency = currency
      self.balance = balance
      self.asOf = asOf
      sourceRaw = source.rawValue
    }
  }

  /// One transaction on an account.
  @Model
  final class Entry {
    /// The source's own ID for it, unique
    /// only within that source.
    var sourceID: String = ""
    /// Who was paid, or who paid.
    var payee: String = ""
    /// Negative for money out (a purchase),
    /// positive for money in (a refund,
    /// pay).
    var amount: Decimal = 0
    /// An ISO 4217 code, e.g. USD.
    var currency: String = "USD"
    var date = Date.now
    /// Authorized but not yet posted.
    var isPending = false
    var account: Account?

    init(
      sourceID: String,
      payee: String,
      amount: Decimal,
      date: Date,
      currency: String = "USD",
      isPending: Bool = false
    ) {
      self.sourceID = sourceID
      self.payee = payee
      self.amount = amount
      self.currency = currency
      self.date = date
      self.isPending = isPending
    }
  }

  /// A bank linked through Plaid (a Plaid
  /// Item), and where its sync stands. Its
  /// access token stays on the backend.
  @Model
  final class Bank {
    /// Plaid's ID for the Item.
    var itemID: String = ""
    /// Where the next sync starts: stored
    /// only with the run of pages that
    /// ends there.
    var cursor: String = ""
    /// The bank wants its sign-in again.
    var needsSignIn = false

    init(itemID: String) {
      self.itemID = itemID
    }
  }
}
