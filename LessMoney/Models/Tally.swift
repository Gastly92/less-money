import Foundation

/// Some transactions' totals, each with an
/// amount for every currency there is.
struct Tally {
  let income: [Overview.Sum]
  /// Money out, less refunds.
  let spent: [Overview.Sum]
  let difference: [Overview.Sum]
  /// What Plaid's categories don't place;
  /// empty when there's none.
  let unplacedIn: [Overview.Sum]
  let unplacedOut: [Overview.Sum]

  init(
    _ entries: [Entry],
    in currencies: [String]
  ) {
    func sums(
      _ kept: (Entry) -> Bool
    ) -> [Overview.Sum] {
      let some = entries.filter(kept)
      return currencies.map { code in
        Overview.Sum(
          currency: code,
          amount: some
            .filter { $0.currency == code }
            .map(\.amount)
            .reduce(0, +)
        )
      }
    }
    let earned = sums {
      $0.counted == .income
    }
    let out = sums {
      $0.counted == .spending
    }
    income = earned
    spent = out.map {
      Overview.Sum(
        currency: $0.currency,
        amount: 0 - $0.amount
      )
    }
    difference = zip(earned, out).map {
      Overview.Sum(
        currency: $0.currency,
        amount: $0.amount + $1.amount
      )
    }
    unplacedIn = sums {
      $0.counted == .unclassified
        && $0.amount > 0
    }
    .filter { $0.amount != 0 }
    unplacedOut = sums {
      $0.counted == .unclassified
        && $0.amount < 0
    }
    .filter { $0.amount != 0 }
  }
}
