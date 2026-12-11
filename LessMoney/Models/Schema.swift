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

/// Accounts and their transactions. Frozen
/// from the first App Store release on: to
/// change a stored model, copy these into a
/// `SchemaV3` (the new shape), point the
/// aliases below at it, add it and a
/// V2 → V3 stage to `Migrations`, and keep
/// the tests that older stores open
/// (`StoreTests`).
///
/// Follows CloudKit's rules so iCloud sync
/// can be added later without a migration:
/// every property has a default,
/// relationships are optional with an
/// inverse, and nothing is unique.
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

/// The models the app uses: the latest
/// schema's.
typealias Account = SchemaV2.Account
typealias Entry = SchemaV2.Entry

/// Every stored-data version, oldest first,
/// and the steps between them.
enum Migrations: SchemaMigrationPlan {
  static var schemas:
    [any VersionedSchema.Type] {
    [SchemaV1.self, SchemaV2.self]
  }

  /// V1 → V2 drops the template's sample
  /// items (only ever sample data) and adds
  /// accounts and transactions.
  static var stages: [MigrationStage] {
    [
      .lightweight(
        fromVersion: SchemaV1.self,
        toVersion: SchemaV2.self
      ),
    ]
  }
}
