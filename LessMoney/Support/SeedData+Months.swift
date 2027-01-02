import Foundation
import SwiftData

/// Months of money in and out, with Plaid's
/// categories, for the Spending screens.
extension SeedData {
  /// The one the user chose to ignore.
  nonisolated static let changed = "concert"
  /// Money in on the card that Plaid gave
  /// no category.
  nonisolated static let credit = "credit"

  /// Marks it, where a sample has it.
  static func ignoreChanged(
    in context: ModelContext
  ) throws {
    let entry = try context.fetch(
      FetchDescriptor<Entry>()
    )
    .first { $0.sourceID == changed }
    entry?.choice = .ignored
  }

  /// The card's nickname in `named`.
  nonisolated static let cardName =
    "Travel card"

  /// Nicknames the card.
  static func nickname(
    in context: ModelContext
  ) throws {
    let card = try context.fetch(
      FetchDescriptor<Account>()
    )
    .first { $0.sourceID == "card" }
    card?.nickname = cardName
  }

  /// The last days' kinds of transactions
  /// (those Plaid didn't place today's, so
  /// always in the current month), then
  /// pay, rent and groceries for four
  /// months before.
  static func months(_ now: Date) -> JSON {
    page(
      "bank",
      accounts: [checking, creditCard],
      added: latest(now) + unplaced(now)
        + moved(now)
        + (1...4).flatMap {
          month($0, before: now)
        }
    )
  }

  /// Euros spent and refunded.
  static func travel(_ now: Date) -> JSON {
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
      ],
      added: [
        entry(
          "hotel",
          on: "eur",
          "Hotel",
          amount: "-240.00",
          day: day(4, before: now),
          currency: "EUR",
          "TRAVEL",
          "LODGING"
        ),
        entry(
          "tour",
          on: "eur",
          "City Tours",
          amount: "35.00",
          day: day(3, before: now),
          currency: "EUR",
          "TRAVEL",
          "OTHER_TRAVEL"
        ),
      ]
    )
  }

  private static func latest(
    _ now: Date
  ) -> [JSON] {
    [
      entry(
        "market",
        on: "card",
        "Green Market",
        amount: "-84.20",
        day: day(2, before: now),
        "FOOD_AND_DRINK",
        "GROCERIES"
      ),
      entry(
        changed,
        on: "card",
        "Concert Tickets",
        amount: "-150.00",
        day: day(3, before: now),
        "ENTERTAINMENT",
        "MUSIC_AND_AUDIO"
      ),
      entry(
        "pay",
        on: "chk",
        "Paycheck",
        amount: "2100.00",
        day: day(5, before: now),
        "INCOME",
        "SALARY"
      ),
    ]
  }

  /// Today's, that Plaid's categories
  /// don't place.
  private static func unplaced(
    _ now: Date
  ) -> [JSON] {
    [
      entry(
        "check",
        on: "chk",
        "Check Deposit",
        amount: "120.00",
        day: day(0, before: now)
      ),
      entry(
        credit,
        on: "card",
        "Statement Credit",
        amount: "25.00",
        day: day(0, before: now)
      ),
      entry(
        "wire",
        on: "chk",
        "Wire",
        amount: "-60.00",
        day: day(0, before: now),
        "TRANSFER_OUT",
        "WIRE"
      ),
    ]
  }

  /// A card payment, on both accounts.
  private static func moved(
    _ now: Date
  ) -> [JSON] {
    [
      ("paid", "chk", "-410.00"),
      ("payment", "card", "410.00"),
    ]
    .map { id, account, amount in
      entry(
        id,
        on: account,
        "Card Payment",
        amount: amount,
        day: day(8, before: now),
        "LOAN_PAYMENTS",
        "CREDIT_CARD_PAYMENT"
      )
    }
  }

  private static func month(
    _ back: Int,
    before now: Date
  ) -> [JSON] {
    let when = day(back * 30, before: now)
    return [
      entry(
        "pay\(back)",
        on: "chk",
        "Paycheck",
        amount: "2100.00",
        day: when,
        "INCOME",
        "SALARY"
      ),
      entry(
        "rent\(back)",
        on: "chk",
        "Rent",
        amount: "-1200.00",
        day: when,
        "RENT_AND_UTILITIES",
        "RENT"
      ),
      entry(
        "food\(back)",
        on: "card",
        "Green Market",
        amount: "-\(150 * back).00",
        day: when,
        "FOOD_AND_DRINK",
        "GROCERIES"
      ),
    ]
  }
}
