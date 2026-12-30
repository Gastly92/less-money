import Foundation

/// The backend's JSON, built for `SeedData`.
extension SeedData {
  /// A page, account or transaction as
  /// the backend's JSON has it.
  typealias JSON = [String: Any]

  static let hour: TimeInterval = 3600

  static func page(
    _ item: String,
    accounts: [JSON],
    added: [JSON] = []
  ) -> JSON {
    [
      "item": item,
      "accounts": accounts,
      "added": added,
      "cursor": "seed-\(item)",
      "taxonomy": "v2",
    ]
  }

  static func failed(
    _ item: String,
    _ error: String
  ) -> JSON {
    ["item": item, "error": error]
  }

  static func account(
    _ id: String,
    _ name: String,
    kind: AccountKind,
    balance: String?,
    currency: String = "USD"
  ) -> JSON {
    var made: JSON = [
      "id": id,
      "name": name,
      "kind": kind.rawValue,
      "currency": currency,
    ]
    if let balance {
      made["balance"] = balance
    }
    return made
  }

  static func entry(
    _ id: String,
    on account: String,
    _ payee: String,
    amount: String,
    day: String,
    pending: Bool = false,
    currency: String = "USD",
    _ category: String = "",
    _ detail: String = ""
  ) -> JSON {
    var made: JSON = [
      "id": id,
      "account": account,
      "payee": payee,
      "amount": amount,
      "currency": currency,
      "date": day,
      "pending": pending,
    ]
    if !category.isEmpty {
      made["category"] = category
      made["detail"] = category + "_"
        + detail
    }
    return made
  }

  /// The day `days` before `now`, as
  /// banks give it ("2026-01-15").
  static func day(
    _ days: Int,
    before now: Date
  ) -> String {
    let date = now - Double(days) * 24 * hour
    let parts = Calendar.current
      .dateComponents(
        [.year, .month, .day], from: date
      )
    return String(
      format: "%04d-%02d-%02d",
      parts.year ?? 0,
      parts.month ?? 0,
      parts.day ?? 0
    )
  }
}
