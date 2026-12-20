@testable import LessMoney
import SwiftData
import XCTest

/// A refresh on demand when a bank couldn't
/// be asked: said whenever the refresh
/// worked, apart from a bank skipped by
/// the cooldown.
@MainActor
final class AskFailedTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "askFailed.\(UUID())"
  ) ?? .standard
  private let pauses = Pauses()

  private var result: String? {
    defaults.string(forKey: SyncResult.key)
  }

  /// Whether a bank couldn't be asked.
  private var unasked: Bool {
    defaults.bool(
      forKey: SyncResult.unaskedKey
    )
  }

  private func make(
    _ web: any Transport
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(
        "https://x.example\nt0"
      ),
      defaults: defaults,
      transport: web,
      waits: [5, 10]
    ) { [pauses] in
      await pauses.pause($0)
    }
  }

  /// A bank asked a few minutes ago: one
  /// refresh. A call that failed, or a
  /// bank that couldn't be asked: one
  /// refresh, and the screen says so.
  func testNotAskedRefreshesOnce()
    async throws {
    let answers = try [
      (AskWeb.asked(false), false),
      (
        TestWeb.reply("{}", status: 500),
        true
      ),
      (TestWeb.reply("{}"), true),
      (AskWeb.failed(), true),
    ]
    for (answer, expected) in answers {
      let web = try RoutedWeb(
        answer, [AskWeb.synced()]
      )
      try await make(web).refreshNow(
        in: context(), now: now
      )
      let sent = await web.sent
      XCTAssertEqual(sent.count, 2)
      XCTAssertEqual(result, "done")
      XCTAssertEqual(unasked, expected)
    }
    XCTAssertEqual(pauses.waits, [])
  }

  /// One bank asked and one that couldn't
  /// be: the refreshes follow, saying
  /// both.
  func testPartFailedSaysSo()
    async throws {
    let web = try RoutedWeb(
      AskWeb.failed(asked: true),
      Array(
        repeating: AskWeb.synced(),
        count: 3
      )
    )
    pauses.during = { [pauses, defaults] in
      pauses.seen.append(
        defaults.bool(
          forKey: SyncResult.unaskedKey
        ) ? "unasked" : nil
      )
    }
    try await make(web).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(
      pauses.seen, ["unasked", "unasked"]
    )
    XCTAssertEqual(result, "done")
    XCTAssertTrue(unasked)
  }

  /// A bank that couldn't be asked while
  /// Plaid is still getting a new bank's:
  /// both are kept, with or without
  /// another bank asked.
  func testFailedAndPreparing()
    async throws {
    let preparing = try TestWeb.sync([
      SyncPages.page(preparing: true),
    ])
    let alone = try RoutedWeb(
      AskWeb.failed(), [preparing]
    )
    try await make(alone).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(result, "preparing")
    XCTAssertTrue(unasked)
    XCTAssertEqual(pauses.waits, [])
    let part = try RoutedWeb(
      AskWeb.failed(asked: true),
      [preparing, preparing, preparing]
    )
    try await make(part).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(result, "preparing")
    XCTAssertTrue(unasked)
    XCTAssertEqual(pauses.waits, [5, 10])
  }

  /// A refresh that isn't on demand, or
  /// removing the token, forgets the bank
  /// that wasn't asked.
  func testPlainRefreshForgets()
    async throws {
    let web = try RoutedWeb(
      asks: [
        AskWeb.failed(), AskWeb.failed(),
      ],
      syncs: Array(
        repeating: AskWeb.synced(),
        count: 3
      )
    )
    let refresher = make(web)
    let context = try context()
    await refresher.refreshNow(
      in: context, now: now
    )
    XCTAssertTrue(unasked)
    await refresher.run(
      in: context, now: now
    )
    XCTAssertFalse(unasked)
    await refresher.refreshNow(
      in: context, now: now
    )
    XCTAssertTrue(unasked)
    refresher.removeToken()
    XCTAssertFalse(unasked)
  }
}
