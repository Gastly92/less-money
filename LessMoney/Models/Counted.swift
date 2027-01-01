import Foundation

/// How a transaction counts toward the
/// Spending screen's totals: by the user's
/// choice, or else by Plaid's category
/// (`docs/BACKEND.md`, "What counts").
enum Counted: String, CaseIterable,
  Identifiable {
  case income, spending
  /// In no total: money moved between the
  /// user's own accounts, or one the user
  /// chose to ignore.
  case ignored
  /// Plaid's category doesn't say: shown
  /// apart, in no total.
  case unclassified

  /// What the user can choose.
  static let choices: [Self] = [
    .income, .spending, .ignored,
  ]

  /// Plaid's transfer categories between
  /// the user's own accounts.
  private static let moves: Set<String> = [
    "TRANSFER_IN_ACCOUNT_TRANSFER",
    "TRANSFER_IN_SAVINGS",
    "TRANSFER_IN_INVESTMENT_AND_"
      + "RETIREMENT_FUNDS",
    "TRANSFER_OUT_ACCOUNT_TRANSFER",
    "TRANSFER_OUT_SAVINGS",
    "TRANSFER_OUT_INVESTMENT_AND_"
      + "RETIREMENT_FUNDS",
    "TRANSFER_OUT_CRYPTO",
  ]
  /// Its categories for payments through
  /// apps such as Venmo.
  private static let apps: Set<String> = [
    "TRANSFER_IN_TRANSFER_IN_FROM_APPS",
    "TRANSFER_OUT_TRANSFER_OUT_FROM_APPS",
  ]

  var id: Self { self }

  var title: String {
    switch self {
    case .income:
      String(localized: "Income")
    case .spending:
      String(localized: "Spending")
    case .ignored:
      String(localized: "Ignored")
    case .unclassified:
      String(localized: "Unclassified")
    }
  }

  /// By Plaid's `category` and narrower
  /// `detail`. `isIn` is money in, and
  /// `isDebt` a credit card or loan
  /// account. Money in that the category
  /// doesn't place, such as a check, is
  /// income, but not on what's owed: there
  /// it may be a refund or a payment.
  static func automatic(
    _ category: String?,
    _ detail: String?,
    isIn: Bool,
    isDebt: Bool
  ) -> Self {
    let placed = placed(
      category,
      detail,
      isIn: isIn,
      isDebt: isDebt
    )
    return placed == .unclassified
      && isIn && !isDebt
      ? .income : placed
  }

  /// By the category alone.
  private static func placed(
    _ category: String?,
    _ detail: String?,
    isIn: Bool,
    isDebt: Bool
  ) -> Self {
    let narrow = detail ?? ""
    switch category {
    case nil, "OTHER":
      return .unclassified
    case "INCOME":
      return isIn ? .income : .unclassified
    case "LOAN_DISBURSEMENTS":
      return .ignored
    case "LOAN_PAYMENTS":
      // A card's payment was spent when
      // the card was; any payment arriving
      // on what's owed was counted where
      // it left.
      let card = "LOAN_PAYMENTS_CREDIT_"
        + "CARD_PAYMENT"
      return narrow == card
        || (isIn && isDebt)
        ? .ignored : .spending
    case "TRANSFER_IN", "TRANSFER_OUT":
      return transfer(narrow, isIn: isIn)
    default:
      // Money in is a refund.
      return .spending
    }
  }

  private static func transfer(
    _ detail: String,
    isIn: Bool
  ) -> Self {
    if moves.contains(detail) {
      return .ignored
    }
    if apps.contains(detail) {
      return isIn ? .income : .spending
    }
    let cash = "TRANSFER_OUT_WITHDRAWAL"
    return detail == cash
      ? .spending : .unclassified
  }
}

/// A choice that couldn't be saved, to try
/// again; nil in it is Automatic.
struct UnsavedChoice {
  let choice: Counted?
}

extension Entry {
  /// The user's choice; nil for automatic.
  var choice: Counted? {
    get {
      countAsRaw.flatMap(
        Counted.init(rawValue:)
      )
    }
    set { countAsRaw = newValue?.rawValue }
  }

  /// Counts it as `choice` and saves. If
  /// that fails, puts the old choice back,
  /// and nothing else: a sync's changes
  /// may be waiting in the same context.
  func count(
    as new: Counted?,
    save: () throws -> Void
  ) -> UnsavedChoice? {
    let old = countAsRaw
    choice = new
    do {
      try save()
      return nil
    } catch {
      countAsRaw = old
      return UnsavedChoice(choice: new)
    }
  }

  /// How Plaid's category counts it.
  var automatic: Counted {
    let kind = account?.kind
    return .automatic(
      category,
      detail,
      isIn: amount > 0,
      isDebt: kind == .credit
        || kind == .loan
    )
  }

  /// How it counts.
  var counted: Counted {
    choice ?? automatic
  }

  /// Plaid's categories as read by people:
  /// FOOD_AND_DRINK_COFFEE under
  /// FOOD_AND_DRINK gives "Food and drink"
  /// and "Coffee". Plaid's own names, not
  /// translated.
  var categoryNames: [String] {
    guard let category else {
      return []
    }
    let narrow = (detail ?? "")
      .replacingOccurrences(
        of: category + "_", with: ""
      )
    return [category, narrow]
      .filter { !$0.isEmpty }
      .map { name in
        let words = name.lowercased()
          .replacingOccurrences(
            of: "_", with: " "
          )
        return words.prefix(1).uppercased()
          + words.dropFirst()
      }
  }
}
