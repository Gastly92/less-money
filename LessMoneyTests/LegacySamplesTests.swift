@testable import LessMoney
import SwiftData
import XCTest

/// What 0.5.0 could save goes: sample
/// accounts with their transactions, and
/// sample purchases even on a linked
/// account. Linked accounts and their bank
/// transactions stay, even one with the
/// same amount or an ID starting with "p".
@MainActor
final class LegacySamplesTests: XCTestCase {
  private let price = Decimal(-650) / 100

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
    let linked = Account(
      name: "Plaid Checking",
      kind: .checking,
      balance: 110,
      asOf: nil,
      source: .plaid
    )
    context.insert(old)
    context.insert(linked)
    add("s0", -1, to: old, in: context)
    add("t0", -1, to: linked, in: context)
    for id in ["pXy7", "p1765991234.5"] {
      add(id, price, to: linked, in: context)
    }
    try context.save()
    LegacySamples.clear(from: context)
    let left = try context.fetch(
      FetchDescriptor<Account>()
    )
    XCTAssertEqual(
      left.map(\.name), ["Plaid Checking"]
    )
    let kept = try context.fetch(
      FetchDescriptor<Entry>(
        sortBy: [SortDescriptor(\.sourceID)]
      )
    )
    XCTAssertEqual(
      kept.map(\.sourceID), ["pXy7", "t0"]
    )
  }

  private func add(
    _ id: String,
    _ amount: Decimal,
    to account: Account,
    in context: ModelContext
  ) {
    let entry = Entry(
      sourceID: id,
      payee: "Payee",
      amount: amount,
      date: .now
    )
    context.insert(entry)
    entry.account = account
  }
}
