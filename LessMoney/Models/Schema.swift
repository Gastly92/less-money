import Foundation
import SwiftData

/// Accounts, their transactions, and the
/// banks linked through Plaid with where
/// each one's sync stands. Frozen from the
/// first App Store release on: to change a
/// stored model, move these to a file of
/// their own as they are, write
/// a `SchemaV6` (the new shape) here, point
/// the aliases below and `AppStore` at it,
/// add it and a V5 → V6 stage to
/// `Migrations`, and test that a V5 store
/// opens (`StoreTests`), keeping the older
/// versions' tests. Until that release
/// no version is added: a model changes
/// here in place (0.12.0 added an
/// account's `nickname`), and the app is
/// deleted and installed again.
///
/// Follows CloudKit's rules so iCloud sync
/// can be added later without a migration:
/// every property has a default,
/// relationships are optional with an
/// inverse, and nothing is unique.
enum SchemaV5: VersionedSchema {
  static var versionIdentifier:
    Schema.Version {
    Schema.Version(5, 0, 0)
  }

  static var models:
    [any PersistentModel.Type] {
    [Account.self, Entry.self, Bank.self]
  }
}

extension SchemaV5 {
  /// One account at a bank, card issuer or
  /// broker, from any source (sample data,
  /// or a bank linked through Plaid).
  @Model
  final class Account {
    /// The bank's name for it, kept as the
    /// bank gives it.
    var name: String = ""
    /// The user's own name for it, shown
    /// in place of the bank's. Empty for
    /// none. Only the user sets it.
    var nickname: String = ""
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
    /// Plaid's broad category for it, e.g.
    /// `INCOME` (`Bank.taxonomy` says from
    /// which list). Plaid's guess. Nil when
    /// it gave none, or the row was stored
    /// before 0.8.1 and not filled in yet.
    var category: String?
    /// Plaid's narrower one, e.g.
    /// `INCOME_SALARY`.
    var detail: String?
    /// How the user chose to count it, a
    /// `Counted`. Nil to go by Plaid's
    /// category, which a choice never
    /// changes. Only the user sets it.
    var countAsRaw: String?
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
    /// Which of Plaid's lists of categories
    /// all its transactions were sent with
    /// ("v2"). Empty while some may lack
    /// them, as in a bank last synced
    /// before 0.8.1: the next refresh fills
    /// them in.
    var taxonomy: String = ""

    init(itemID: String) {
      self.itemID = itemID
    }
  }
}

/// The models the app uses: the latest
/// schema's.
typealias Account = SchemaV5.Account
typealias Entry = SchemaV5.Entry
typealias Bank = SchemaV5.Bank

/// Every stored-data version, oldest first,
/// and the steps between them.
enum Migrations: SchemaMigrationPlan {
  static var schemas:
    [any VersionedSchema.Type] {
    [
      SchemaV1.self,
      SchemaV2.self,
      SchemaV3.self,
      SchemaV4.self,
      SchemaV5.self,
    ]
  }

  /// V1 → V2 drops the template's sample
  /// items (only ever sample data) and adds
  /// accounts and transactions. V2 → V3
  /// adds linked banks and each account's
  /// source ID and bank, empty for the
  /// accounts already stored. V3 → V4 adds
  /// each transaction's categories and each
  /// bank's taxonomy, empty until the
  /// next refresh fills them in. V4 → V5
  /// adds the user's choice of how to
  /// count each transaction: none yet.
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
      .lightweight(
        fromVersion: SchemaV3.self,
        toVersion: SchemaV4.self
      ),
      .lightweight(
        fromVersion: SchemaV4.self,
        toVersion: SchemaV5.self
      ),
    ]
  }
}
