import Foundation
import SwiftData

/// Made-up accounts and transactions: for
/// tests, screenshots, and trying the app
/// (the empty overview offers them). Their
/// names are translated, as someone trying
/// the app reads them.
enum SeedData {
  private static let hour: TimeInterval =
    3600

  /// Which sample accounts to add.
  enum Sample {
    /// One account of each kind, with
    /// recent transactions.
    case everyKind
    /// One in euros that's out of date,
    /// and one with no balance.
    case gaps
    /// The credit card and its
    /// transactions, one still pending.
    case card
    /// A bank linked through Plaid: its
    /// accounts and transactions.
    case linked
    /// The same bank, wanting its sign-in
    /// again.
    case signIn
  }

  /// Adds `sample`, as of a few hours
  /// before `now`.
  static func insert(
    into context: ModelContext,
    now: Date = .now,
    _ sample: Sample = .everyKind
  ) {
    switch sample {
    case .everyKind:
      insertEveryKind(
        into: context,
        now: now
      )
    case .gaps:
      insertGaps(into: context, now: now)
    case .card:
      insertCard(into: context, now: now)
    case .linked, .signIn:
      insertLinked(
        into: context,
        now: now,
        signIn: sample == .signIn
      )
    }
    // Saving links each transaction into
    // its account's list (the other side of
    // `Entry.account`) before anything reads
    // it.
    try? context.save()
  }

  /// A made-up purchase at `now`, on the
  /// first account by name (none if there
  /// are no accounts), to see the widget
  /// update.
  static func purchase(
    in context: ModelContext,
    at now: Date
  ) {
    var first = FetchDescriptor<Account>(
      sortBy: [SortDescriptor(\.name)]
    )
    first.fetchLimit = 1
    let id = now.timeIntervalSince1970
    let entry = Entry(
      sourceID: "p\(id)",
      payee: String(localized: "Bakery"),
      amount: money(-650),
      date: now
    )
    context.insert(entry)
    entry.account = try? context
      .fetch(first).first
    try? context.save()
  }

  private static func insertEveryKind(
    into context: ModelContext,
    now: Date
  ) {
    let checking = Account(
      name: String(
        localized: "Everyday Checking"
      ),
      kind: .checking,
      balance: money(248_137),
      asOf: now - 2 * hour
    )
    context.insert(checking)
    insertCard(into: context, now: now)
    for account in saved(now: now) {
      context.insert(account)
    }
    add(
      [
        Entry(
          sourceID: "k0",
          payee: String(
            localized: "Paycheck"
          ),
          amount: money(215_000),
          date: now - 24 * hour
        ),
      ],
      to: checking,
      in: context
    )
  }

  private static func insertCard(
    into context: ModelContext,
    now: Date
  ) {
    let card = Account(
      name: String(
        localized: "Travel Rewards Card"
      ),
      kind: .credit,
      balance: money(61_245),
      asOf: now - 2 * hour
    )
    context.insert(card)
    add(
      spending(now: now),
      to: card,
      in: context
    )
  }

  /// Money set aside: savings as of two
  /// hours ago, investments as of a day.
  private static func saved(
    now: Date
  ) -> [Account] {
    [
      Account(
        name: String(
          localized: "Rainy Day Savings"
        ),
        kind: .savings,
        balance: money(820_000),
        asOf: now - 2 * hour
      ),
      Account(
        name: String(
          localized: "Retirement Fund"
        ),
        kind: .investment,
        balance: money(4_531_092),
        asOf: now - 24 * hour
      ),
    ]
  }

  /// The card's transactions: two today, one
  /// still pending, and one two days ago.
  private static func spending(
    now: Date
  ) -> [Entry] {
    let spent = now - 3 * hour
    return [
      Entry(
        sourceID: "c2",
        payee: String(
          localized: "Corner Market"
        ),
        amount: money(-4218),
        date: spent,
        isPending: true
      ),
      Entry(
        sourceID: "c1",
        payee: String(
          localized: "City Transit"
        ),
        amount: money(-290),
        date: spent
      ),
      Entry(
        sourceID: "c0",
        payee: String(
          localized: "Coffee Bar"
        ),
        amount: money(-475),
        date: now - 48 * hour
      ),
    ]
  }

  /// An account in another currency that
  /// hasn't updated in five days, and one
  /// the source gave no balance for.
  private static func insertGaps(
    into context: ModelContext,
    now: Date
  ) {
    context.insert(
      Account(
        name: String(
          localized: "Euro Account"
        ),
        kind: .checking,
        balance: money(125_000),
        asOf: now - 120 * hour,
        currency: "EUR"
      )
    )
    context.insert(
      Account(
        name: String(
          localized: "Old Brokerage"
        ),
        kind: .investment,
        balance: nil,
        asOf: nil
      )
    )
  }

  /// A linked bank's checking account,
  /// card and loan, as of an hour ago.
  private static func insertLinked(
    into context: ModelContext,
    now: Date,
    signIn: Bool
  ) {
    let bank = Bank(itemID: "b0")
    bank.needsSignIn = signIn
    context.insert(bank)
    let made = [
      linked(
        "a0",
        String(
          localized: "Sandbox Checking"
        ),
        .checking,
        money(125_040)
      ),
      linked(
        "a1",
        String(
          localized: "Sandbox Card"
        ),
        .credit,
        money(41_280)
      ),
      linked(
        "a2",
        String(
          localized: "Student Loan"
        ),
        .loan,
        money(652_620)
      ),
    ]
    for account in made {
      account.asOf = now - hour
      context.insert(account)
    }
    add(
      [
        Entry(
          sourceID: "t1",
          payee: String(
            localized: "Coffee Bar"
          ),
          amount: money(-475),
          date: now - 3 * hour,
          isPending: true
        ),
        Entry(
          sourceID: "t0",
          payee: String(
            localized: "Paycheck"
          ),
          amount: money(215_000),
          date: now - 24 * hour
        ),
      ],
      to: made[0],
      in: context
    )
  }

  /// One of the linked bank's accounts.
  private static func linked(
    _ id: String,
    _ name: String,
    _ kind: AccountKind,
    _ balance: Decimal
  ) -> Account {
    let account = Account(
      name: name,
      kind: kind,
      balance: balance,
      asOf: nil,
      source: .plaid
    )
    account.sourceID = id
    account.bankID = "b0"
    return account
  }

  /// `entries`, on `account`.
  private static func add(
    _ entries: [Entry],
    to account: Account,
    in context: ModelContext
  ) {
    for entry in entries {
      context.insert(entry)
      entry.account = account
    }
  }

  /// An exact amount from cents (a decimal
  /// literal would go through a binary
  /// double and come out a hair off).
  private static func money(
    _ cents: Int
  ) -> Decimal {
    Decimal(cents) / 100
  }
}
