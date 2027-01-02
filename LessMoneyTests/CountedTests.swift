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
    // Money out is money out.
    XCTAssertEqual(
      counted("INCOME"), .spending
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
        isIn ? .income : .spending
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

  /// What the category doesn't settle
  /// counts by which way the money went;
  /// money in on a card or loan lowers
  /// spending, as a refund does.
  func testUnplaced() {
    for category in [
      nil, "OTHER", "TRANSFER_IN",
    ] {
      XCTAssertEqual(
        counted(category, isIn: true),
        .income
      )
      XCTAssertEqual(
        counted(
          category, isIn: true, isDebt: true
        ),
        .spending
      )
      for isDebt in [false, true] {
        XCTAssertEqual(
          counted(category, isDebt: isDebt),
          .spending
        )
      }
    }
  }

  /// Money from a payment app is income,
  /// on a card too; taken back, it's money
  /// out, whatever Plaid calls it.
  func testFromApps() {
    let apps = "TRANSFER_IN_FROM_APPS"
    for isDebt in [false, true] {
      XCTAssertEqual(
        counted(
          "TRANSFER_IN",
          apps,
          isIn: true,
          isDebt: isDebt
        ),
        .income
      )
      XCTAssertEqual(
        counted(
          "TRANSFER_IN",
          apps,
          isDebt: isDebt
        ),
        .spending
      )
    }
  }

  /// A transfer with no narrower category
  /// goes by the way too.
  func testBareTransfer() {
    XCTAssertEqual(
      Counted.automatic(
        "TRANSFER_OUT",
        nil,
        isIn: false,
        isDebt: false
      ),
      .spending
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
    for choice in Counted.allCases {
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
