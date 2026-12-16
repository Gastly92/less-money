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

  func testOwedIsNeverCountedAsHeld() {
    let overview = Overview(accounts: [
      account(.checking, 100),
      account(
        .savings, Decimal(string: "0.10")
      ),
      account(.investment, 50),
      account(.credit, 30),
    ])
    let total = overview.totals.first
    XCTAssertEqual(overview.totals.count, 1)
    XCTAssertEqual(
      total?.assets,
      Decimal(string: "150.10")
    )
    XCTAssertEqual(total?.owed, 30)
    XCTAssertEqual(
      total?.net,
      Decimal(string: "120.10")
    )
    XCTAssertTrue(overview.notes.isEmpty)
  }

  func testCurrenciesStayApart() {
    let overview = Overview(accounts: [
      account(.checking, 10, cur: "USD"),
      account(.checking, 20, cur: "EUR"),
      account(.credit, 5, cur: "EUR"),
    ])
    let codes = overview.totals.map(\.id)
    XCTAssertEqual(codes, ["EUR", "USD"])
    XCTAssertEqual(
      overview.totals.map(\.net), [15, 10]
    )
    XCTAssertEqual(overview.notes, [
      "Totals are kept per currency, "
        + "never converted.",
    ])
  }

  func testMissingBalancesAreLeftOut() {
    let one = Overview(accounts: [
      account(.checking, 10),
      account(.investment, nil),
    ])
    XCTAssertEqual(one.missing, 1)
    XCTAssertEqual(one.totals.first?.net, 10)
    XCTAssertEqual(one.notes, [
      "1 account has no balance, so the "
        + "totals leave it out.",
    ])
    let two = Overview(accounts: [
      account(.investment, nil),
      account(.credit, nil),
    ])
    XCTAssertTrue(two.totals.isEmpty)
    XCTAssertEqual(two.notes, [
      "2 accounts have no balance, so the "
        + "totals leave them out.",
    ])
  }

  func testGroupsGoInKindOrder() {
    let overview = Overview(accounts: [
      account(.investment, 1, name: "I"),
      account(.checking, 1, name: "C"),
      account(.investment, 1, name: "J"),
    ])
    XCTAssertEqual(
      overview.groups.map(\.id),
      [.checking, .investment]
    )
    XCTAssertEqual(
      overview.groups.last?.accounts
        .map(\.name),
      ["I", "J"]
    )
  }

  func testEmptyOverview() {
    let overview = Overview(accounts: [])
    XCTAssertTrue(overview.groups.isEmpty)
    XCTAssertTrue(overview.totals.isEmpty)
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
    let dates = [0, 5, 5, 3, 1]
    let ids = ["a", "d", "b", "c", "e"]
    for (id, hours) in zip(ids, dates) {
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
    let overview = Overview(accounts: [card])
    // Newest first; the tie at hour 5 goes
    // by ID; only the first three.
    XCTAssertEqual(
      overview.recent.map(\.sourceID),
      ["b", "d", "c"]
    )
  }

  func testStaleAfterThreeDays() {
    let limit = now - Overview.staleAfter
    XCTAssertFalse(
      Overview.isStale(limit, now: now)
    )
    XCTAssertTrue(
      Overview.isStale(limit - 1, now: now)
    )
    XCTAssertFalse(
      Overview.isStale(nil, now: now)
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
      "Plaid Sandbox"
    )
  }

  /// A loan is owed, like a card; other
  /// accounts are held.
  func testLoansAreOwed() {
    let overview = Overview(accounts: [
      account(.other, 40),
      account(.loan, 100),
    ])
    let total = overview.totals.first
    XCTAssertEqual(total?.assets, 40)
    XCTAssertEqual(total?.owed, 100)
    XCTAssertEqual(total?.net, -60)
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
