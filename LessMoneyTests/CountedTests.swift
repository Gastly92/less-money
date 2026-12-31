@testable import LessMoney
import XCTest

/// How each of Plaid's categories counts,
/// and the user's choice over it.
@MainActor
final class CountedTests: XCTestCase,
  SyncTesting {
  /// Money in (or out) under `category`,
  /// `detail` without its prefix.
  private func counted(
    _ category: String?,
    _ detail: String = "X",
    isIn: Bool = false,
    isDebt: Bool = false
  ) -> Counted {
    .automatic(
      category,
      category.map { $0 + "_" + detail },
      isIn: isIn,
      isDebt: isDebt
    )
  }

  func testIncome() {
    XCTAssertEqual(
      counted("INCOME", isIn: true), .income
    )
    // A reversal isn't spending.
    XCTAssertEqual(
      counted("INCOME"), .unclassified
    )
    // Money a loan pays out isn't earned.
    XCTAssertEqual(
      counted(
        "LOAN_DISBURSEMENTS", isIn: true
      ),
      .ignored
    )
  }

  /// Purchases, and refunds with them.
  func testSpending() {
    for isIn in [false, true] {
      XCTAssertEqual(
        counted(
          "FOOD_AND_DRINK", isIn: isIn
        ),
        .spending
      )
    }
  }

  /// A card payment counts nowhere; a
  /// mortgage where it's paid, not where
  /// it arrives.
  func testLoanPayments() {
    let card = "CREDIT_CARD_PAYMENT"
    let home = "MORTGAGE_PAYMENT"
    let loan = "LOAN_PAYMENTS"
    XCTAssertEqual(
      counted(loan, card), .ignored
    )
    XCTAssertEqual(
      counted(
        loan, card, isIn: true, isDebt: true
      ),
      .ignored
    )
    XCTAssertEqual(
      counted(loan, home), .spending
    )
    XCTAssertEqual(
      counted(
        loan, home, isIn: true, isDebt: true
      ),
      .ignored
    )
    // Money back on checking.
    XCTAssertEqual(
      counted(loan, home, isIn: true),
      .spending
    )
  }

  func testTransfers() {
    let funds =
      "INVESTMENT_AND_RETIREMENT_FUNDS"
    for way in ["IN", "OUT"] {
      let transfer = "TRANSFER_\(way)"
      let isIn = way == "IN"
      for own in [
        "ACCOUNT_TRANSFER", "SAVINGS", funds,
      ] {
        XCTAssertEqual(
          counted(
            transfer, own, isIn: isIn
          ),
          .ignored,
          "\(way) \(own)"
        )
      }
      XCTAssertEqual(
        counted(
          transfer,
          "TRANSFER_\(way)_FROM_APPS",
          isIn: isIn
        ),
        isIn ? .income : .spending
      )
      XCTAssertEqual(
        counted(
          transfer, "WIRE", isIn: isIn
        ),
        isIn ? .income : .unclassified
      )
    }
    let out = "TRANSFER_OUT"
    XCTAssertEqual(
      counted(out, "CRYPTO"), .ignored
    )
    XCTAssertEqual(
      counted(out, "WITHDRAWAL"), .spending
    )
    XCTAssertEqual(
      counted(
        "TRANSFER_IN", "DEPOSIT", isIn: true
      ),
      .income
    )
  }

  /// Money in that isn't placed is income,
  /// but on a card or loan, where it may
  /// be a refund or a payment.
  func testUnplacedMoneyIn() {
    for category in [nil, "OTHER"] {
      XCTAssertEqual(
        counted(category, isIn: true),
        .income
      )
      XCTAssertEqual(
        counted(
          category, isIn: true, isDebt: true
        ),
        .unclassified
      )
    }
  }

  func testUnplaced() {
    XCTAssertEqual(
      counted(nil), .unclassified
    )
    XCTAssertEqual(
      counted("OTHER", "OTHER"),
      .unclassified
    )
    XCTAssertEqual(
      Counted.automatic(
        "TRANSFER_OUT",
        nil,
        isIn: false,
        isDebt: false
      ),
      .unclassified
    )
  }

  /// A choice wins, leaves Plaid's category
  /// as it is, and undone goes back to it.
  func testChoiceAndUndo() throws {
    let context = try context()
    let entry = Entry(
      sourceID: "t0",
      payee: "Cafe",
      amount: -5,
      date: .now
    )
    context.insert(entry)
    XCTAssertEqual(entry.categoryNames, [])
    entry.category = "FOOD_AND_DRINK"
    XCTAssertEqual(
      entry.categoryNames, ["Food and drink"]
    )
    entry.detail = "FOOD_AND_DRINK_COFFEE"
    let names = ["Food and drink", "Coffee"]
    XCTAssertEqual(
      entry.categoryNames, names
    )
    XCTAssertEqual(entry.counted, .spending)
    for choice in Counted.choices {
      entry.choice = choice
      XCTAssertEqual(entry.counted, choice)
      XCTAssertEqual(
        entry.automatic, .spending
      )
    }
    entry.choice = nil
    XCTAssertEqual(entry.counted, .spending)
    XCTAssertEqual(
      entry.categoryNames, names
    )
  }
}
