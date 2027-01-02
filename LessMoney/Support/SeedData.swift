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
    /// The same, with the card nicknamed.
    case named
    /// A bank in euros that's out of date,
    /// and an account with no balance.
    case gaps
    /// A credit card and its transactions,
    /// one still pending.
    case card
    /// Checking and a card, with five
    /// months of money in and out.
    case months
    /// The same, and a bank in euros.
    case currencies
    /// Pay and rent that repeat, and a gym
    /// that stopped.
    case repeating
    /// A phone plan that's a few days late.
    case late
    /// Checking, a card and a loan.
    case linked
    /// The same bank, wanting its sign-in
    /// again.
    case signIn
  }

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
    try? ignoreChanged(in: context)
    if sample == .named {
      try? nickname(in: context)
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
    case .everyKind, .named:
      [([everyKind(now)], now)]
    case .card:
      [([card(now)], now)]
    case .linked:
      [([linked(now)], now)]
    case .months:
      [([months(now)], now)]
    case .repeating:
      [([repeating(now)], now)]
    case .late:
      [([late(now)], now)]
    case .currencies:
      [([months(now), travel(now)], now)]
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

  static var checking: JSON {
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

  static var creditCard: JSON {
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
}
