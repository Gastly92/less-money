@testable import LessMoney
import SwiftData
import XCTest

/// Stored data survives app updates.
@MainActor
final class StoreTests: XCTestCase {
  /// A store file of this test's own.
  private let url = URL.temporaryDirectory
    .appending(path: UUID().uuidString)

  /// A store the first build wrote (models
  /// frozen in `SchemaV1`) opens in this
  /// version, through its migrations. Its
  /// sample items are dropped. Keep this
  /// test as later versions add schemas.
  func testVersion1StoreOpens() throws {
    defer { removeStore() }
    let created = Date(
      timeIntervalSince1970: 86_400
    )
    try autoreleasepool {
      let old = try ModelContainer(
        for: Schema(
          versionedSchema: SchemaV1.self
        ),
        configurations: ModelConfiguration(
          url: url
        )
      )
      let item = SchemaV1.Item(
        title: "Groceries",
        created: created
      )
      old.mainContext.insert(item)
      try old.mainContext.save()
      let saved = try old.mainContext.fetch(
        FetchDescriptor<SchemaV1.Item>()
      )
      XCTAssertEqual(
        saved.map(\.title), ["Groceries"]
      )
      XCTAssertEqual(
        saved.first?.created, created
      )
    }

    let store = try AppStore.open(
      ModelConfiguration(url: url)
    )
    let accounts = try store.mainContext
      .fetch(FetchDescriptor<Account>())
    XCTAssertTrue(accounts.isEmpty)
  }

  /// Accounts, exact decimal amounts and
  /// their transactions come back as saved.
  func testAccountsRoundTrip() throws {
    defer { removeStore() }
    try autoreleasepool {
      let store = try AppStore.open(
        ModelConfiguration(url: url)
      )
      let context = store.mainContext
      SeedData.insert(into: context)
      SeedData.insert(into: context, .gaps)
    }

    let store = try AppStore.open(
      ModelConfiguration(url: url)
    )
    let accounts = try store.mainContext
      .fetch(FetchDescriptor<Account>())
    let byName = Dictionary(
      uniqueKeysWithValues: accounts.map {
        ($0.name, $0)
      }
    )
    let checking =
      byName["Everyday Checking"]
    XCTAssertEqual(
      checking?.balance,
      Decimal(string: "2481.37")
    )
    XCTAssertEqual(
      checking?.entries?.map(\.payee),
      ["Paycheck"]
    )
    XCTAssertEqual(
      byName["Euro Account"]?.currency, "EUR"
    )
    XCTAssertNil(
      byName["Old Brokerage"]?.balance
    )
    XCTAssertEqual(accounts.count, 6)
  }

  /// Each version, and a step between each
  /// two.
  func testPlanHasEachVersion() {
    XCTAssertEqual(
      SchemaV2.versionIdentifier,
      Schema.Version(2, 0, 0)
    )
    XCTAssertEqual(
      Migrations.schemas.count, 2
    )
    XCTAssertEqual(
      Migrations.stages.count, 1
    )
  }

  /// The store and SQLite's side files.
  private func removeStore() {
    for end in ["", "-shm", "-wal"] {
      let file = URL(
        fileURLWithPath: url.path() + end
      )
      try? FileManager.default
        .removeItem(at: file)
    }
  }
}
