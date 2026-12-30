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
    let checking = byName["Plaid Checking"]
    XCTAssertEqual(
      checking?.balance,
      Decimal(string: "110.00")
    )
    XCTAssertEqual(
      checking?.entries?.map(\.payee),
      ["United Airlines"]
    )
    XCTAssertEqual(
      byName["Plaid IRA"]?.balance,
      Decimal(string: "320.76")
    )
    XCTAssertEqual(
      byName["Plaid Credit Card"]?
        .entries?.count,
      3
    )
    XCTAssertEqual(accounts.count, 4)
  }

  /// A store TestFlight 0.4 wrote
  /// (`SchemaV2`) opens in this version
  /// with its accounts and transactions;
  /// they get no source ID or bank, and
  /// no bank is linked.
  func testVersion2StoreOpens() throws {
    defer { removeStore() }
    try writeVersion2()
    let store = try AppStore.open(
      ModelConfiguration(url: url)
    )
    let context = store.mainContext
    let accounts = try context.fetch(
      FetchDescriptor<Account>()
    )
    let card = try XCTUnwrap(accounts.first)
    XCTAssertEqual(accounts.count, 1)
    XCTAssertEqual(
      card.balance,
      Decimal(string: "12.34")
    )
    XCTAssertEqual(card.kind, .credit)
    XCTAssertTrue(card.sourceID.isEmpty)
    XCTAssertTrue(card.bankID.isEmpty)
    XCTAssertEqual(
      card.entries?.map(\.payee), ["Shop"]
    )
    XCTAssertEqual(
      try context.fetchCount(
        FetchDescriptor<Bank>()
      ),
      0
    )
  }

  /// A card with one transaction, stored
  /// as TestFlight 0.4 did.
  private func writeVersion2() throws {
    try autoreleasepool {
      let old = try ModelContainer(
        for: Schema(
          versionedSchema: SchemaV2.self
        ),
        configurations: ModelConfiguration(
          url: url
        )
      )
      let context = old.mainContext
      let card = SchemaV2.Account(
        name: "Card",
        kind: .credit,
        balance: Decimal(string: "12.34"),
        asOf: nil
      )
      let entry = SchemaV2.Entry(
        sourceID: "e0",
        payee: "Shop",
        amount: -5,
        date: .distantPast
      )
      context.insert(card)
      context.insert(entry)
      entry.account = card
      try context.save()
    }
  }

  /// A store TestFlight 0.8.0 wrote
  /// (`SchemaV3`) opens in this version
  /// with its account, transaction and
  /// bank. They have no category, so the
  /// bank's next sync starts over.
  func testVersion3StoreOpens() throws {
    defer { removeStore() }
    try writeVersion3()
    let store = try AppStore.open(
      ModelConfiguration(url: url)
    )
    let context = store.mainContext
    let entry = try XCTUnwrap(
      context.fetch(
        FetchDescriptor<Entry>()
      ).first
    )
    XCTAssertEqual(entry.sourceID, "t0")
    XCTAssertEqual(entry.payee, "Shop")
    XCTAssertEqual(
      entry.amount,
      Decimal(string: "-5.67")
    )
    XCTAssertNil(entry.category)
    XCTAssertNil(entry.detail)
    XCTAssertEqual(
      entry.account?.sourceID, "a0"
    )
    XCTAssertEqual(
      entry.account?.bankID, "i0"
    )
    XCTAssertEqual(
      entry.account?.source, .plaid
    )
    let bank = try XCTUnwrap(
      context.fetch(
        FetchDescriptor<Bank>()
      ).first
    )
    XCTAssertEqual(bank.itemID, "i0")
    XCTAssertEqual(bank.cursor, "c1")
    XCTAssertTrue(bank.taxonomy.isEmpty)
    XCTAssertTrue(
      try Syncing.cursors(in: context)
        .isEmpty
    )
  }

  /// A linked bank with one account and
  /// transaction, stored as TestFlight
  /// 0.8.0 did.
  private func writeVersion3() throws {
    try autoreleasepool {
      let old = try ModelContainer(
        for: Schema(
          versionedSchema: SchemaV3.self
        ),
        configurations: ModelConfiguration(
          url: url
        )
      )
      try fillVersion3(old.mainContext)
    }
  }

  private func fillVersion3(
    _ context: ModelContext
  ) throws {
    let account = SchemaV3.Account(
      name: "Card",
      kind: .credit,
      balance: Decimal(string: "12.34"),
      asOf: nil,
      source: .plaid
    )
    account.sourceID = "a0"
    account.bankID = "i0"
    let entry = SchemaV3.Entry(
      sourceID: "t0",
      payee: "Shop",
      amount: Decimal(string: "-5.67") ?? 0,
      date: .distantPast
    )
    let bank = SchemaV3.Bank(itemID: "i0")
    bank.cursor = "c1"
    context.insert(account)
    context.insert(entry)
    context.insert(bank)
    entry.account = account
    try context.save()
  }

  /// Each version, and a step between each
  /// two.
  func testPlanHasEachVersion() {
    XCTAssertEqual(
      SchemaV4.versionIdentifier,
      Schema.Version(4, 0, 0)
    )
    XCTAssertEqual(
      Migrations.schemas.count, 4
    )
    XCTAssertEqual(
      Migrations.stages.count, 3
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
