import Foundation
import SwiftData

/// The stored data as the first build
/// (TestFlight 0.0.1, the template's sample)
/// wrote it. Frozen: never edit it, so
/// stores written then still open.
enum SchemaV1: VersionedSchema {
  static var versionIdentifier:
    Schema.Version {
    Schema.Version(1, 0, 0)
  }

  static var models:
    [any PersistentModel.Type] {
    [Item.self]
  }
}

extension SchemaV1 {
  /// The template's sample item.
  @Model
  final class Item {
    var title: String = ""
    var created = Date.now

    init(title: String, created: Date) {
      self.title = title
      self.created = created
    }
  }
}

/// Accounts and their transactions, as
/// TestFlight 0.4 stored them. Frozen:
/// never edit it.
enum SchemaV2: VersionedSchema {
  static var versionIdentifier:
    Schema.Version {
    Schema.Version(2, 0, 0)
  }

  static var models:
    [any PersistentModel.Type] {
    [Account.self, Entry.self]
  }
}

extension SchemaV2 {
  /// One account at a bank, card issuer or
  /// broker, from any source (sample data
  /// for now; manual or linked later).
  @Model
  final class Account {
    var name: String = ""
    /// An `AccountKind`.
    var kindRaw: String = "checking"
    /// An ISO 4217 code, e.g. USD.
    var currency: String = "USD"
    /// What the account holds, or for a
    /// credit card what's owed. Nil when the
    /// source gave none.
    var balance: Decimal?
    /// When the source last reported the
    /// balance.
    var asOf: Date?
    /// An `AccountSource`.
    var sourceRaw: String = "sample"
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
}

/// Accounts, their transactions, and the
/// banks linked through Plaid with where
/// each one's sync stands. Frozen from the
/// first App Store release on: to change a
/// stored model, copy these into a
/// `SchemaV4` (the new shape), point the
/// aliases below at it, add it and a
/// V3 → V4 stage to `Migrations`, and keep
/// the tests that older stores open
/// (`StoreTests`).
///
/// Follows CloudKit's rules so iCloud sync
/// can be added later without a migration:
/// every property has a default,
/// relationships are optional with an
/// inverse, and nothing is unique.
enum SchemaV3: VersionedSchema {
  static var versionIdentifier:
    Schema.Version {
    Schema.Version(3, 0, 0)
  }

  static var models:
    [any PersistentModel.Type] {
    [Account.self, Entry.self, Bank.self]
  }
}

extension SchemaV3 {
  /// One account at a bank, card issuer or
  /// broker, from any source (sample data,
  /// or a bank linked through Plaid).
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
    /// Where the next sync starts: sent
    /// back only once the changes before
    /// it are stored.
    var cursor: String = ""
    /// Where the current run of pages
    /// began, to start again from if the
    /// data changes midway.
    var roundStart: String = ""
    /// The bank wants its sign-in again.
    var needsSignIn = false

    init(itemID: String) {
      self.itemID = itemID
    }
  }
}

/// The models the app uses: the latest
/// schema's.
typealias Account = SchemaV3.Account
typealias Entry = SchemaV3.Entry
typealias Bank = SchemaV3.Bank

/// Every stored-data version, oldest first,
/// and the steps between them.
enum Migrations: SchemaMigrationPlan {
  static var schemas:
    [any VersionedSchema.Type] {
    [
      SchemaV1.self,
      SchemaV2.self,
      SchemaV3.self,
    ]
  }

  /// V1 → V2 drops the template's sample
  /// items (only ever sample data) and adds
  /// accounts and transactions. V2 → V3
  /// adds linked banks and each account's
  /// source ID and bank, empty for the
  /// accounts already stored.
  static var stages: [MigrationStage] {
    [
      .lightweight(
        fromVersion: SchemaV1.self,
        toVersion: SchemaV2.self
      ),
      .lightweight(
        fromVersion: SchemaV2.self,
        toVersion: SchemaV3.self
      ),
    ]
  }
}
