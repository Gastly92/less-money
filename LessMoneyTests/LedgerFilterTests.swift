@testable import LessMoney
import SwiftData
import XCTest

/// What the Transactions screen's search
/// and ranges keep (`Ledger.Filter`).
@MainActor
final class LedgerFilterTests: XCTestCase {
  private let now = TestScreens.now
  private var store: ModelContainer?

  /// A transaction `days` ago.
  private func entry(
    _ payee: String,
    _ amount: Decimal,
    days: Double = 0,
    currency: String = "USD"
  ) throws -> Entry {
    let opened = try store
      ?? AppStore.open(inMemory: true)
    store = opened
    let made = Entry(
      sourceID: payee,
      payee: payee,
      amount: amount,
      date: now - days * 86_400,
      currency: currency
    )
    opened.mainContext.insert(made)
    return made
  }

  /// What's listed `hours` from noon,
  /// under a filter `change` sets up.
  private func listed(
    _ entries: [Entry],
    hours: Double = 0,
    locale: String = "en_US",
    _ change: (inout Ledger.Filter) -> Void
  ) -> [String] {
    var utc = Calendar(
      identifier: .gregorian
    )
    utc.timeZone = .gmt
    var filter = Ledger.Filter(now: now)
    change(&filter)
    return Ledger(
      entries: entries,
      filter: filter,
      now: now + hours * 3600,
      calendar: utc,
      locale: Locale(identifier: locale)
    )
    .entries.map(\.payee)
  }

  /// Part of a name finds it, whatever
  /// its case or accents, and spaces
  /// around the text don't count.
  func testTextFindsNames() throws {
    let all = try [
      entry("Corner Café", -1),
      entry("Bookshop", -2, days: 1),
    ]
    XCTAssertEqual(
      listed(all) { $0.text = " cafe " },
      ["Corner Café"]
    )
    XCTAssertEqual(
      listed(all) { $0.text = "O" },
      ["Corner Café", "Bookshop"]
    )
    XCTAssertEqual(
      listed(all) { $0.text = "bank" }, []
    )
    XCTAssertEqual(
      listed(all) { $0.text = "  " }.count, 2
    )
  }

  /// Custom dates list their first and
  /// last day in full, whatever the time
  /// those were picked at, and no day
  /// outside them.
  func testCustomDatesCountInFull()
    throws {
    let all = try [2.0, 3, 5, 6].map {
      try entry("d\(Int($0))", -1, days: $0)
    }
    let day = 86_400.0
    for hours in [-11.0, 0, 11] {
      let shift = hours * 3600
      XCTAssertEqual(
        listed(all) {
          $0.period = .custom
          $0.first = now - 5 * day + shift
          $0.last = now - 3 * day - shift
        },
        ["d3", "d5"]
      )
    }
    // The dates as first set: the 30 days
    // up to now.
    XCTAssertEqual(
      listed(all) { $0.period = .custom }
        .count,
      4
    )
    // Dates the wrong way round list
    // nothing.
    XCTAssertEqual(
      listed(all) {
        $0.period = .custom
        $0.first = now
        $0.last = now - 6 * day
      },
      []
    )
  }

  /// Amounts count by size, money in and
  /// out alike, with both limits listed.
  func testAmountsBySize() throws {
    let all = try [
      entry("in", 50),
      entry("out", -20, days: 1),
      entry("small", -5, days: 2),
    ]
    XCTAssertEqual(
      listed(all) { $0.least = "20" },
      ["in", "out"]
    )
    XCTAssertEqual(
      listed(all) { $0.most = "20" },
      ["out", "small"]
    )
    XCTAssertEqual(
      listed(all) {
        $0.least = "5.5"
        $0.most = "49.99"
      },
      ["out"]
    )
    // Limits the wrong way round list
    // nothing.
    XCTAssertEqual(
      listed(all) {
        $0.least = "30"
        $0.most = "10"
      },
      []
    )
  }

  /// A limit is read as the phone's
  /// region writes numbers; text that
  /// isn't a number limits nothing.
  func testAmountsAsTyped() throws {
    let all = try [
      entry("big", -7.6),
      entry("small", -7.4, days: 1),
    ]
    XCTAssertEqual(
      listed(all, locale: "de_DE") {
        $0.least = "7,5"
      },
      ["big"]
    )
    XCTAssertEqual(
      listed(all) { $0.least = "x" }.count,
      2
    )
  }

  /// A limit is the same number in every
  /// currency: nothing is converted.
  func testAmountsInTheirOwnCurrency()
    throws {
    let all = try [
      entry("won", -100, currency: "KRW"),
      entry("dollars", 100, days: 1),
      entry(
        "euros",
        -99,
        days: 2,
        currency: "EUR"
      ),
    ]
    XCTAssertEqual(
      listed(all) { $0.least = "100" },
      ["won", "dollars"]
    )
    XCTAssertEqual(
      listed(all) { $0.most = "99" },
      ["euros"]
    )
  }

  /// The custom dates start out as the
  /// days "Last 30 days" lists, also
  /// when the clocks changed in between:
  /// half past midnight on March 9 2026
  /// in Los Angeles, a day after they
  /// went forward.
  func testCustomDatesStartAsLastThirty()
    throws {
    var local = Calendar(
      identifier: .gregorian
    )
    local.timeZone = try XCTUnwrap(
      TimeZone(
        identifier: "America/Los_Angeles"
      )
    )
    let late = try XCTUnwrap(
      local.date(
        from: DateComponents(
          year: 2026,
          month: 3,
          day: 9,
          hour: 0,
          minute: 30
        )
      )
    )
    var month = Ledger.Filter(
      now: late, calendar: local
    )
    month.period = .month
    var custom = month
    custom.period = .custom
    let preset = month.days(
      now: late, calendar: local
    )
    let picked = custom.days(
      now: late, calendar: local
    )
    XCTAssertEqual(
      picked.first, preset.first
    )
    XCTAssertEqual(
      picked.first,
      local.date(
        from: DateComponents(
          year: 2026, month: 2, day: 7
        )
      )
    )
  }

  /// Every filter at once.
  func testFiltersCombine() throws {
    let all = try [
      entry("Bakery", -8),
      entry("Bakery two", -30, days: 1),
      entry("Bakery old", -30, days: 9),
      entry("Cinema", -30, days: 1),
    ]
    XCTAssertEqual(
      listed(all) {
        $0.text = "bakery"
        $0.period = .week
        $0.least = "10"
      },
      ["Bakery two"]
    )
  }
}
