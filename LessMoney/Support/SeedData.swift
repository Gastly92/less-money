import Foundation
import SwiftData

/// Sandbox banks for tests, screenshots and
/// UI tests: replies shaped like the
/// backend's `POST /api/sync` (`SyncReply`),
/// stored through `Syncing` as a refresh
/// stores them. The names are Plaid
/// Sandbox's, untranslated like any bank's.
@MainActor
enum SeedData {
  /// Which banks to add.
  enum Sample {
    /// Checking, savings, a card and an
    /// IRA, with recent transactions.
    case everyKind
    /// A bank in euros that's out of date,
    /// and an account with no balance.
    case gaps
    /// A credit card and its transactions,
    /// one still pending.
    case card
    /// Checking, a card and a loan.
    case linked
    /// The same bank, wanting its sign-in
    /// again.
    case signIn
  }

  /// A page, account or transaction as
  /// the backend's JSON has it.
  private typealias JSON = [String: Any]

  private static let hour: TimeInterval =
    3600

  /// Stores `sample` as refreshes up to
  /// `now` would have.
  static func insert(
    into context: ModelContext,
    now: Date = .now,
    _ sample: Sample = .everyKind
  ) {
    for (pages, when) in replies(
      sample, now: now
    ) {
      _ = try? store(pages, when, context)
    }
  }

  /// Reads `pages` as a reply that came
  /// `when` and stores it.
  private static func store(
    _ pages: [JSON],
    _ when: Date,
    _ context: ModelContext
  ) throws -> Syncing.Round {
    let data = try JSONSerialization.data(
      withJSONObject: ["items": pages]
    )
    let reply = try JSONDecoder().decode(
      SyncReply.self, from: data
    )
    var staged = Syncing.Staged()
    return try Syncing.apply(
      reply,
      staged: &staged,
      in: context,
      now: when
    )
  }

  /// Each reply in turn, with when it
  /// came. Each lists every bank, as the
  /// backend's do: one left out is removed.
  private static func replies(
    _ sample: Sample,
    now: Date
  ) -> [([JSON], Date)] {
    let unreachable = failed(
      "euro", "unavailable"
    )
    let signIn = failed(
      "bank", "reconnect"
    )
    return switch sample {
    case .everyKind:
      [([everyKind(now)], now)]
    case .card:
      [([card(now)], now)]
    case .linked:
      [([linked(now)], now)]
    case .gaps:
      [
        ([euro], now - 120 * hour),
        ([unreachable, brokerage], now),
      ]
    case .signIn:
      [
        ([linked(now)], now - hour),
        ([signIn], now),
      ]
    }
  }

  private static func everyKind(
    _ now: Date
  ) -> JSON {
    page(
      "bank",
      accounts: [
        checking, savings, creditCard, ira,
      ],
      added: spending(now) + [refund(now)]
    )
  }

  private static func card(
    _ now: Date
  ) -> JSON {
    page(
      "bank",
      accounts: [creditCard],
      added: spending(now)
    )
  }

  private static func linked(
    _ now: Date
  ) -> JSON {
    let climb = entry(
      "climb",
      on: "chk",
      "Touchstone Climbing",
      amount: "-78.50",
      day: day(0, before: now),
      pending: true
    )
    return page(
      "bank",
      accounts: [
        checking, creditCard, studentLoan,
      ],
      added: [climb, refund(now)]
    )
  }

  private static var euro: JSON {
    page(
      "euro",
      accounts: [
        account(
          "eur",
          "Plaid Euro Checking",
          kind: .checking,
          balance: "1250.00",
          currency: "EUR"
        ),
      ]
    )
  }

  private static var brokerage: JSON {
    page(
      "brokerage",
      accounts: [
        account(
          "brk",
          "Plaid Brokerage",
          kind: .investment,
          balance: nil
        ),
      ]
    )
  }

  private static var checking: JSON {
    account(
      "chk",
      "Plaid Checking",
      kind: .checking,
      balance: "110.00"
    )
  }

  private static var savings: JSON {
    account(
      "sav",
      "Plaid Saving",
      kind: .savings,
      balance: "210.00"
    )
  }

  private static var creditCard: JSON {
    account(
      "card",
      "Plaid Credit Card",
      kind: .credit,
      balance: "410.00"
    )
  }

  private static var ira: JSON {
    account(
      "ira",
      "Plaid IRA",
      kind: .investment,
      balance: "320.76"
    )
  }

  private static var studentLoan: JSON {
    account(
      "loan",
      "Plaid Student Loan",
      kind: .loan,
      balance: "65262.00"
    )
  }

  /// The card's: two today, one still
  /// pending, and one two days ago.
  private static func spending(
    _ now: Date
  ) -> [JSON] {
    let today = day(0, before: now)
    return [
      entry(
        "uber",
        on: "card",
        "Uber",
        amount: "-6.33",
        day: today
      ),
      entry(
        "mcd",
        on: "card",
        "McDonald's",
        amount: "-12.00",
        day: today,
        pending: true
      ),
      entry(
        "spark",
        on: "card",
        "SparkFun",
        amount: "-89.40",
        day: day(2, before: now)
      ),
    ]
  }

  /// Money in on checking, yesterday.
  private static func refund(
    _ now: Date
  ) -> JSON {
    entry(
      "united",
      on: "chk",
      "United Airlines",
      amount: "500.00",
      day: day(1, before: now)
    )
  }

  private static func page(
    _ item: String,
    accounts: [JSON],
    added: [JSON] = []
  ) -> JSON {
    [
      "item": item,
      "accounts": accounts,
      "added": added,
      "cursor": "seed-\(item)",
    ]
  }

  private static func failed(
    _ item: String,
    _ error: String
  ) -> JSON {
    ["item": item, "error": error]
  }

  private static func account(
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

  private static func entry(
    _ id: String,
    on account: String,
    _ payee: String,
    amount: String,
    day: String,
    pending: Bool = false
  ) -> JSON {
    [
      "id": id,
      "account": account,
      "payee": payee,
      "amount": amount,
      "currency": "USD",
      "date": day,
      "pending": pending,
    ]
  }

  /// The day `days` before `now`, as
  /// banks give it ("2026-01-15").
  private static func day(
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
