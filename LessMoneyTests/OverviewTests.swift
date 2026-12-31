@testable import LessMoney
import XCTest

@MainActor
final class OverviewTests: XCTestCase {
  private let now = Date(
    timeIntervalSince1970: 1_768_478_400
  )

  private func account(
    _ kind: AccountKind,
    _ balance: Decimal?,
    cur: String = "USD",
    name: String = "A"
  ) -> Account {
    Account(
      name: name,
      kind: kind,
      balance: balance,
      asOf: now,
      currency: cur
    )
  }

  private func summed(
    _ accounts: [Account]
  ) -> Overview {
    Overview(accounts: accounts, now: now)
  }

  private func lines(
    _ groups: [Overview.Group]
  ) -> [String] {
    groups.map {
      "\($0.kind.rawValue): "
        + text($0.sums)
    }
  }

  private func text(
    _ sums: [Overview.Sum]
  ) -> String {
    sums.map {
      "\($0.currency) \($0.amount)"
    }
    .joined(separator: ", ")
  }

  /// What the summary shows, in order:
  /// each kind with its sums as "USD 10",
  /// and Net cash.
  private func lines(
    _ overview: Overview
  ) -> [String] {
    let net = overview.netCash.map {
      ["net: " + text($0)]
    }
    return lines(overview.cash)
      + (net ?? [])
      + lines(overview.others)
  }

  func testEachKindIsSummed() {
    let overview = summed([
      account(.other, 7),
      account(.loan, 900),
      account(.investment, 50),
      account(
        .savings, Decimal(string: "0.10")
      ),
      account(.savings, 2),
      account(.credit, 30),
      account(.checking, 100),
      account(.checking, 5),
    ])
    XCTAssertEqual(lines(overview), [
      "checking: USD 105",
      "credit: USD 30",
      "net: USD 75",
      "savings: USD 2.1",
      "investment: USD 50",
      "loan: USD 900",
      "other: USD 7",
    ])
    XCTAssertFalse(overview.isEmpty)
    XCTAssertTrue(overview.notes.isEmpty)
  }

  /// Net cash shows with either kind:
  /// owing more than is held makes it
  /// negative.
  func testNetCashNeedsEitherKind() {
    let cards = summed([
      account(.credit, 30),
      account(.savings, 10),
    ])
    XCTAssertEqual(lines(cards), [
      "credit: USD 30",
      "net: USD -30",
      "savings: USD 10",
    ])
    let cash = summed([
      account(.checking, 30),
    ])
    XCTAssertEqual(lines(cash), [
      "checking: USD 30", "net: USD 30",
    ])
    let neither = summed([
      account(.savings, 10),
      account(.loan, 5),
    ])
    XCTAssertEqual(lines(neither), [
      "savings: USD 10", "loan: USD 5",
    ])
    XCTAssertFalse(neither.isEmpty)
  }

  func testCurrenciesStayApart() {
    let overview = summed([
      account(.checking, 10, cur: "USD"),
      account(.checking, 20, cur: "EUR"),
      account(.credit, 5, cur: "EUR"),
    ])
    XCTAssertEqual(lines(overview), [
      "checking: EUR 20, USD 10",
      "credit: EUR 5",
      "net: EUR 15, USD 10",
    ])
    XCTAssertEqual(overview.notes, [
      "Sums are kept per currency, never "
        + "converted.",
    ])
  }

  func testMissingBalancesAreLeftOut() {
    let one = summed([
      account(.checking, 10),
      account(.checking, nil),
      account(.investment, nil, cur: "EUR"),
    ])
    XCTAssertEqual(one.missing, 2)
    XCTAssertEqual(lines(one), [
      "checking: USD 10",
      "net: USD 10",
      "investment: ",
    ])
    // The account in euros has no balance,
    // so there is one currency.
    XCTAssertEqual(one.notes, [
      "2 accounts have no balance, so the "
        + "sums leave them out.",
    ])
    let two = summed([
      account(.credit, nil),
    ])
    XCTAssertEqual(lines(two), [
      "credit: ", "net: ",
    ])
    XCTAssertEqual(two.notes, [
      "1 account has no balance, so the "
        + "sums leave it out.",
    ])
  }

  func testGroupsKeepTheirAccounts() {
    let overview = summed([
      account(.investment, 1, name: "I"),
      account(.checking, 1, name: "C"),
      account(.investment, 1, name: "J"),
    ])
    let groups = overview.cash
      + overview.others
    XCTAssertEqual(
      groups.map(\.id),
      [.checking, .investment]
    )
    XCTAssertEqual(
      groups.last?.accounts.map(\.name),
      ["I", "J"]
    )
  }

  /// Closed accounts are in no group, sum
  /// or count of missing balances.
  func testClosedAccountsShowNowhere() {
    let gone = account(.checking, 40)
    gone.isClosed = true
    let blank = account(.loan, nil)
    blank.isClosed = true
    let overview = summed([
      gone, blank, account(.checking, 2),
    ])
    XCTAssertEqual(lines(overview), [
      "checking: USD 2", "net: USD 2",
    ])
    XCTAssertTrue(overview.notes.isEmpty)
  }

  func testEmptyOverview() {
    let overview = summed([])
    XCTAssertTrue(overview.isEmpty)
    XCTAssertNil(overview.netCash)
    XCTAssertTrue(overview.recent.isEmpty)
    XCTAssertTrue(overview.notes.isEmpty)
  }

  func testRecentIsNewestFirst() throws {
    let store = try AppStore.open(
      inMemory: true
    )
    let context = store.mainContext
    let card = account(.credit, 1)
    context.insert(card)
    // Fifteen, an hour apart, but the
    // last two at the same time.
    let ids = "abcdefghijklmno".map {
      String($0)
    }
    for (place, id) in ids.enumerated() {
      let hours = min(place, 13)
      let entry = Entry(
        sourceID: id,
        payee: id,
        amount: -1,
        date: now + Double(hours) * 3600
      )
      context.insert(entry)
      entry.account = card
    }
    try context.save()
    let overview = summed([card])
    // Newest first; the tie goes by ID;
    // only as many as the large widget
    // fits.
    XCTAssertEqual(
      overview.recent.map(\.sourceID)
        .joined(),
      "nomlkjihgfedc"
    )
  }

  func testKindTitles() {
    XCTAssertEqual(
      AccountKind.allCases.map(\.title),
      [
        "Checking", "Savings",
        "Credit cards", "Investments",
        "Loans", "Other accounts",
      ]
    )
    XCTAssertEqual(
      AccountSource.sample.label,
      "Sample data"
    )
    XCTAssertEqual(
      AccountSource.plaid.label,
      "Plaid"
    )
  }

  /// Raw values a later version might
  /// write read as the defaults.
  func testUnknownRawValues() {
    let odd = account(.savings, 1)
    odd.kindRaw = "pension"
    odd.sourceRaw = "bank"
    XCTAssertEqual(odd.kind, .checking)
    XCTAssertEqual(odd.source, .sample)
  }
}
