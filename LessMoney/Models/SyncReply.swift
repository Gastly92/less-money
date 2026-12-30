import Foundation

/// What the backend's `POST /api/sync`
/// answers (`backend/lessmoney/api.py`):
/// a page of changes, or an error, for each
/// linked bank. Amounts and days are read
/// here, so a reply that can't be read
/// changes nothing.
struct SyncReply: Decodable {
  let items: [BankPage]
}

/// One linked bank's part of a sync reply.
struct BankPage: Decodable {
  /// What came back for the bank.
  enum Outcome: Equatable {
    /// Changes to store.
    case changes
    /// The bank wants its sign-in again.
    case signIn
    /// The data changed midway through a
    /// run of pages: start it again.
    case restart
    /// Not reachable now; try later.
    case unavailable
  }

  private enum Keys: String, CodingKey {
    case item, error, accounts, added
    case modified, removed, cursor, more
    case preparing, taxonomy, complete
  }

  /// Plaid's ID for the Item.
  let item: String
  let outcome: Outcome
  /// Every open account at the bank: any
  /// other is closed.
  let accounts: [SyncedAccount]
  /// New and changed transactions.
  let changed: [SyncedEntry]
  /// IDs of transactions to delete.
  let removed: [String]
  /// Where the next sync starts. Empty
  /// while Plaid is still preparing the
  /// bank: start from the beginning then.
  let cursor: String
  /// More pages wait.
  let more: Bool
  /// Plaid hasn't got the bank's
  /// transactions yet.
  let preparing: Bool
  /// Which of Plaid's lists of categories
  /// its transactions use ("v2"). Empty
  /// from a backend that sends none.
  let taxonomy: String
  /// Plaid says it has the bank's whole
  /// history, not just its latest part.
  let complete: Bool

  init(from decoder: any Decoder) throws {
    let box = try decoder.container(
      keyedBy: Keys.self
    )
    item = try box.decode(
      String.self, forKey: .item
    )
    outcome = try Self.outcome(
      box.decodeIfPresent(
        String.self, forKey: .error
      )
    )
    accounts = try box.list(.accounts)
    let added: [SyncedEntry] =
      try box.list(.added)
    let modified: [SyncedEntry] =
      try box.list(.modified)
    changed = added + modified
    removed = try box.list(.removed)
    cursor = try box.decodeIfPresent(
      String.self, forKey: .cursor
    ) ?? ""
    more = try box.decodeIfPresent(
      Bool.self, forKey: .more
    ) ?? false
    preparing = try box.decodeIfPresent(
      Bool.self, forKey: .preparing
    ) ?? false
    taxonomy = try box.decodeIfPresent(
      String.self, forKey: .taxonomy
    ) ?? ""
    complete = try box.decodeIfPresent(
      Bool.self, forKey: .complete
    ) ?? false
  }

  /// The outcome an error code names.
  private static func outcome(
    _ error: String?
  ) -> Outcome {
    guard let error else {
      return .changes
    }
    let named: [String: Outcome] = [
      "reconnect": .signIn,
      "restart": .restart,
    ]
    return named[error] ?? .unavailable
  }
}

/// An account as the backend sends it.
struct SyncedAccount: Decodable {
  private enum Keys: String, CodingKey {
    case id, name, kind, balance, currency
  }

  /// The source's own ID for it.
  let id: String
  let name: String
  let kind: AccountKind
  let balance: Decimal?
  let currency: String?

  init(from decoder: any Decoder) throws {
    let box = try decoder.container(
      keyedBy: Keys.self
    )
    id = try box.decode(
      String.self, forKey: .id
    )
    name = try box.decode(
      String.self, forKey: .name
    )
    let raw = try box.decode(
      String.self, forKey: .kind
    )
    kind = AccountKind(rawValue: raw)
      ?? .other
    balance = try box.decodeIfPresent(
      String.self, forKey: .balance
    )
    .map { try box.money($0, .balance) }
    currency = try box.decodeIfPresent(
      String.self, forKey: .currency
    )
  }
}

/// A transaction as the backend sends it.
struct SyncedEntry: Decodable {
  private enum Keys: String, CodingKey {
    case id, account, payee, amount
    case currency, date, pending, replaces
    case category, detail
  }

  /// The source's own ID for it.
  let id: String
  /// Its account's source ID.
  let account: String
  let payee: String
  /// Negative for money out.
  let amount: Decimal
  let currency: String?
  let day: Day
  let isPending: Bool
  /// The pending transaction this posted
  /// one takes the place of, if any.
  let replaces: String?
  /// Plaid's broad and narrower category,
  /// if it gave any.
  let category: String?
  let detail: String?

  init(from decoder: any Decoder) throws {
    let box = try decoder.container(
      keyedBy: Keys.self
    )
    id = try box.decode(
      String.self, forKey: .id
    )
    account = try box.decode(
      String.self, forKey: .account
    )
    payee = try box.decode(
      String.self, forKey: .payee
    )
    amount = try box.money(
      box.decode(
        String.self, forKey: .amount
      ),
      .amount
    )
    currency = try box.decodeIfPresent(
      String.self, forKey: .currency
    )
    day = try Day(
      box.decode(String.self, forKey: .date),
      key: .date,
      in: box
    )
    isPending = try box.decode(
      Bool.self, forKey: .pending
    )
    replaces = try box.decodeIfPresent(
      String.self, forKey: .replaces
    )
    category = try box.decodeIfPresent(
      String.self, forKey: .category
    )
    detail = try box.decodeIfPresent(
      String.self, forKey: .detail
    )
  }
}

/// A calendar day with no time or zone, as
/// banks give it ("2026-01-15").
struct Day: Equatable {
  let year: Int
  let month: Int
  let day: Int

  /// Reads "yyyy-mm-dd", failing the
  /// decoding otherwise.
  init<Keys: CodingKey>(
    _ text: String,
    key: Keys,
    in box: KeyedDecodingContainer<Keys>
  ) throws {
    let parts = text.split(separator: "-")
      .compactMap { Int($0) }
    guard parts.count == 3 else {
      throw DecodingError
        .dataCorruptedError(
          forKey: key,
          in: box,
          debugDescription: text
        )
    }
    year = parts[0]
    month = parts[1]
    day = parts[2]
  }

  /// Noon that day in `calendar`'s time
  /// zone, so it shows as the same day
  /// wherever the phone is set.
  func date(in calendar: Calendar) -> Date {
    let parts = DateComponents(
      year: year,
      month: month,
      day: day,
      hour: 12
    )
    return calendar.date(from: parts)
      ?? .distantPast
  }
}

extension KeyedDecodingContainer {
  /// A list that may be missing: empty
  /// then.
  func list<Item: Decodable>(
    _ key: Key
  ) throws -> [Item] {
    try decodeIfPresent(
      [Item].self, forKey: key
    ) ?? []
  }

  /// An exact amount sent as a string
  /// ("-12.50"): a JSON number would go
  /// through a binary double.
  func money(
    _ text: String,
    _ key: Key
  ) throws -> Decimal {
    let posix = Locale(
      identifier: "en_US_POSIX"
    )
    guard let value = Decimal(
      string: text, locale: posix
    ) else {
      throw DecodingError
        .dataCorruptedError(
          forKey: key,
          in: self,
          debugDescription: text
        )
    }
    return value
  }
}
