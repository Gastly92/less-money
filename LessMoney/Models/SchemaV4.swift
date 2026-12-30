import Foundation
import SwiftData

/// Accounts, their transactions with
/// Plaid's categories, and the banks linked
/// through Plaid, as TestFlight 0.8.1
/// stored them. Frozen: never edit it.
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
