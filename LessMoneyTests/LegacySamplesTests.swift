@testable import LessMoney
import SwiftData
import XCTest

/// The sample accounts 0.5.0 could save go,
/// with their transactions; linked ones
/// stay.
@MainActor
final class LegacySamplesTests: XCTestCase {
  func testSamplesGo() throws {
    let stored = try AppStore.open(
      inMemory: true
    )
    let context = stored.mainContext
    let old = Account(
      name: "Everyday Checking",
      kind: .checking,
      balance: 1,
      asOf: nil
    )
    context.insert(old)
    let spent = Entry(
      sourceID: "s0",
      payee: "Bakery",
      amount: -1,
      date: .now
    )
    context.insert(spent)
    spent.account = old
    context.insert(
      Account(
        name: "Plaid Checking",
        kind: .checking,
        balance: 110,
        asOf: nil,
        source: .plaid
      )
    )
    try context.save()
    LegacySamples.clear(from: context)
    let left = try context.fetch(
      FetchDescriptor<Account>()
    )
    XCTAssertEqual(
      left.map(\.name), ["Plaid Checking"]
    )
    XCTAssertEqual(
      try context.fetchCount(
        FetchDescriptor<Entry>()
      ),
      0
    )
  }
}
