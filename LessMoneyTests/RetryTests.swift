@testable import LessMoney
import SwiftData
import XCTest

/// A refresh that fails tries again a few
/// times before it says so.
@MainActor
final class RetryTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "retry.\(UUID())"
  ) ?? .standard
  private let pauses = Pauses()

  private var result: String? {
    defaults.string(forKey: SyncResult.key)
  }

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
      waits: [5],
      retries: [1, 3]
    ) { [pauses] in
      await pauses.pause($0)
    }
  }

  private func lost() -> TestWeb.Reply {
    .failure(
      URLError(.networkConnectionLost)
    )
  }

  /// Coming back to the app: the network
  /// is there on the last try. Until then
  /// the screens hear of no failure.
  func testWorksInTheEnd() async throws {
    let down = try TestWeb.sync([
      SyncPages.failed("i0", "unavailable"),
    ])
    let web = try TestWeb([
      lost(), down, AskWeb.synced(),
    ])
    pauses.during = { [pauses, defaults] in
      pauses.seen.append(
        defaults.string(
          forKey: SyncResult.key
        )
      )
      pauses.seen.append(
        defaults.string(
          forKey: AskPhase.key
        )
      )
    }
    try await make(web).run(
      in: context(), now: now
    )
    XCTAssertEqual(pauses.waits, [1, 3])
    XCTAssertEqual(
      pauses.seen,
      [nil, "refreshing", nil, "refreshing"]
    )
    XCTAssertEqual(result, "done")
  }

  /// Once every try has failed, it says so.
  func testFailsAfterTheLast()
    async throws {
    let web = TestWeb([])
    try await make(web).run(
      in: context(), now: now
    )
    let sent = await web.sent
    XCTAssertEqual(sent.count, 3)
    XCTAssertEqual(result, "failed")
  }

  /// A refused token won't be accepted a
  /// moment later.
  func testRefusedIsNotTriedAgain()
    async throws {
    let web = try TestWeb([
      TestWeb.reply("{}", status: 401),
    ])
    try await make(web).run(
      in: context(), now: now
    )
    let sent = await web.sent
    XCTAssertEqual(sent.count, 1)
    XCTAssertEqual(pauses.waits, [])
    XCTAssertEqual(result, "refused")
  }

  /// Nothing more goes to a backend whose
  /// token was removed meanwhile.
  func testStopsWithoutItsToken()
    async throws {
    let web = TestWeb([])
    let refresher = make(web)
    pauses.during = {
      refresher.removeToken()
    }
    try await refresher.run(
      in: context(), now: now
    )
    let sent = await web.sent
    XCTAssertEqual(sent.count, 1)
    XCTAssertEqual(pauses.waits, [1])
    XCTAssertNil(result)
  }

  /// Asking the banks tries again too. The
  /// lost call may have asked one, so the
  /// refreshes follow though the backend
  /// says it asked none just now.
  func testAskingTriesAgain()
    async throws {
    let web = try RoutedWeb(
      asks: [lost(), AskWeb.asked(false)],
      syncs: [
        AskWeb.synced(), AskWeb.synced(),
      ]
    )
    try await make(web).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(pauses.waits, [1, 5])
    XCTAssertEqual(result, "done")
    XCTAssertFalse(unasked)
  }
}
