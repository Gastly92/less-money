@testable import LessMoney
import SwiftData
import XCTest

/// A store TestFlight 0.8.1 wrote
/// (`SchemaV4`) opens in this version with
/// its categories, each transaction counted
/// by them.
@MainActor
final class StoreChoiceTests: XCTestCase {
  private let url = URL.temporaryDirectory
    .appending(path: UUID().uuidString)

  func testVersion4StoreOpens() throws {
    defer {
      for end in ["", "-shm", "-wal"] {
        try? FileManager.default.removeItem(
          at: URL(
            fileURLWithPath: url.path() + end
          )
        )
      }
    }
    try autoreleasepool {
      let old = try ModelContainer(
        for: Schema(
          versionedSchema: SchemaV4.self
        ),
        configurations: ModelConfiguration(
          url: url
        )
      )
      try fill(old.mainContext)
    }
    let store = try AppStore.open(
      ModelConfiguration(url: url)
    )
    let context = store.mainContext
    let entry = try XCTUnwrap(
      context.fetch(
        FetchDescriptor<Entry>()
      ).first
    )
    XCTAssertEqual(entry.payee, "Employer")
    XCTAssertEqual(entry.amount, 100)
    XCTAssertEqual(entry.category, "INCOME")
    XCTAssertEqual(
      entry.detail, "INCOME_SALARY"
    )
    XCTAssertNil(entry.choice)
    XCTAssertEqual(entry.counted, .income)
    XCTAssertEqual(
      entry.account?.sourceID, "a0"
    )
    let bank = try XCTUnwrap(
      context.fetch(
        FetchDescriptor<Bank>()
      ).first
    )
    XCTAssertEqual(bank.cursor, "c1")
    XCTAssertEqual(bank.taxonomy, "v2")
  }

  private func fill(
    _ context: ModelContext
  ) throws {
    let account = SchemaV4.Account(
      name: "Checking",
      kind: .checking,
      balance: 1,
      asOf: nil,
      source: .plaid
    )
    account.sourceID = "a0"
    let entry = SchemaV4.Entry(
      sourceID: "t0",
      payee: "Employer",
      amount: 100,
      date: .distantPast
    )
    entry.category = "INCOME"
    entry.detail = "INCOME_SALARY"
    let bank = SchemaV4.Bank(itemID: "i0")
    bank.cursor = "c1"
    bank.taxonomy = "v2"
    context.insert(account)
    context.insert(entry)
    context.insert(bank)
    entry.account = account
    try context.save()
  }
}
