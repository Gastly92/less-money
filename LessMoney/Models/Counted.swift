import Foundation

/// How a transaction counts toward the
/// Spending screen's totals: by the user's
/// choice, or else by Plaid's category and
/// which way the money went
/// (`docs/BACKEND.md`, "What counts").
enum Counted: String, CaseIterable,
  Identifiable {
  case income, spending
  /// In no total: money moved between the
  /// user's own accounts, or one the user
  /// chose to ignore.
  case ignored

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
  /// Its category for money that came in
  /// through an app such as Venmo.
  private static let fromApps =
    "TRANSFER_IN_TRANSFER_IN_FROM_APPS"

  var id: Self { self }

  var title: String {
    switch self {
    case .income:
      String(localized: "Income")
    case .spending:
      String(localized: "Spending")
    case .ignored:
      String(localized: "Ignored")
    }
  }

  /// By Plaid's `category` and narrower
  /// `detail`. `isIn` is money in, and
  /// `isDebt` a credit card or loan
  /// account. What the category doesn't
  /// settle, such as a check or a wire, is
  /// income if it came in and spending if
  /// it went out. Money in on what's owed
  /// lowers spending, as a refund does.
  static func automatic(
    _ category: String?,
    _ detail: String?,
    isIn: Bool,
    isDebt: Bool
  ) -> Self {
    let narrow = detail ?? ""
    let plain: Self = isIn && !isDebt
      ? .income : .spending
    switch category {
    case nil, "OTHER":
      return plain
    case "INCOME":
      return isIn ? .income : .spending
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
      if moves.contains(narrow) {
        return .ignored
      }
      return isIn && narrow == fromApps
        ? .income : plain
    default:
      // Money in is a refund.
      return .spending
    }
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
