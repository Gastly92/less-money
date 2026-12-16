@testable import LessMoney
import SwiftData
import XCTest

/// One refresh at a time: a second joins
/// the first, and a reply that comes after
/// the token changed is dropped, so a token
/// never reaches another host.
@MainActor
final class RefreshOrderTests: XCTestCase,
  SyncTesting {
  /// Settings of this test's own, so each
  /// starts empty.
  private let defaults = UserDefaults(
    suiteName: "order.\(UUID())"
  ) ?? .standard

  /// Token t0 for https://x.example.
  private func refresher(
    _ web: HeldWeb
  ) -> Refresher {
    defaults.set(
      "https://x.example",
      forKey: BankStatus.addressKey
    )
    return Refresher(
      tokens: MemoryTokens("t0"),
      defaults: defaults,
      transport: web
    )
  }

  private var result: String? {
    defaults.string(forKey: SyncResult.key)
  }

  /// A page adding account `id`.
  private func adds(
    _ id: String
  ) throws -> TestWeb.Reply {
    try TestWeb.sync([
      SyncPages.page(
        accounts: [SyncPages.account(id)]
      ),
    ])
  }

  /// A refresh asked for while one runs
  /// joins it: one request, one result.
  func testOneRefreshAtATime()
    async throws {
    let context = try context()
    let web = HeldWeb()
    let refreshing = refresher(web)
    let first = Task {
      await refreshing.run(
        in: context, now: now
      )
    }
    let second = Task {
      await refreshing.run(
        in: context, now: now
      )
    }
    await web.wait(for: 1)
    try await web.answer(0, with: adds("a0"))
    await first.value
    await second.value
    let sent = await web.sent
    XCTAssertEqual(sent.count, 1)
    XCTAssertEqual(result, "done")
    XCTAssertEqual(
      try accounts(context).count, 1
    )
  }

  /// A reply that comes after the token
  /// was removed stores nothing and
  /// records nothing.
  func testRemovedTokenDropsReply()
    async throws {
    let context = try context()
    let web = HeldWeb()
    let refreshing = refresher(web)
    let job = Task {
      await refreshing.run(
        in: context, now: now
      )
    }
    await web.wait(for: 1)
    refreshing.removeToken()
    try await web.answer(0, with: adds("a0"))
    await job.value
    XCTAssertTrue(
      try accounts(context).isEmpty
    )
    XCTAssertNil(result)
  }

  /// A token saved for another host goes
  /// only there, and only it does: the
  /// refresh begun before is dropped, and
  /// one asked for meanwhile starts afresh.
  func testNewHostGetsOnlyNewToken()
    async throws {
    let context = try context()
    let web = HeldWeb()
    let refreshing = refresher(web)
    let old = Task {
      await refreshing.run(
        in: context, now: now
      )
    }
    await web.wait(for: 1)
    XCTAssertTrue(
      refreshing.save(
        token: "t1",
        address: "https://y.example"
      )
    )
    let new = Task {
      await refreshing.run(
        in: context, now: now
      )
    }
    try await web.answer(0, with: adds("a0"))
    await web.wait(for: 2)
    try await web.answer(1, with: adds("a1"))
    await old.value
    await new.value
    let sent = await web.sent
    XCTAssertEqual(
      sent.map { $0.url?.host() },
      ["x.example", "y.example"]
    )
    XCTAssertEqual(
      sent.map {
        $0.value(
          forHTTPHeaderField: "Authorization"
        )
      },
      ["Bearer t0", "Bearer t1"]
    )
    XCTAssertEqual(
      try accounts(context).map(\.sourceID),
      ["a1"]
    )
    XCTAssertEqual(result, "done")
  }
}
