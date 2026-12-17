import Foundation
import SwiftData

extension SeedData {
  /// A linked bank's checking account,
  /// card and loan, as of an hour ago.
  static func insertLinked(
    into context: ModelContext,
    now: Date,
    signIn: Bool
  ) {
    let bank = Bank(itemID: "b0")
    bank.needsSignIn = signIn
    context.insert(bank)
    let made = linkedAccounts()
    for account in made {
      account.asOf = now - hour
      context.insert(account)
    }
    add(
      linkedEntries(now: now),
      to: made[0],
      in: context
    )
  }

  /// The checking account first.
  private static func linkedAccounts()
    -> [Account] {
    [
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
  }

  /// Pay, and a coffee still pending.
  private static func linkedEntries(
    now: Date
  ) -> [Entry] {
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
    ]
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
}
