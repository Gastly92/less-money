@testable import LessMoney
import SwiftData
import XCTest

/// A refresh on demand: the banks asked
/// first, further refreshes while Plaid
/// fetches, and what stops them.
@MainActor
final class AskingTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "asking.\(UUID())"
  ) ?? .standard
  private let pauses = Pauses()

  private var result: String? {
    defaults.string(forKey: SyncResult.key)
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

  /// Notes the result during each pause.
  private func watch() {
    pauses.during = { [pauses, defaults] in
      pauses.seen.append(
        defaults.string(
          forKey: SyncResult.key
        )
      )
    }
  }

  /// Asked first, then a refresh, then one
  /// more after each wait, saying so
  /// meanwhile.
  func testAskedRefreshesAgain()
    async throws {
    let web = try TestWeb([
      AskWeb.asked(true),
      AskWeb.synced(),
      AskWeb.synced(),
      AskWeb.synced(),
    ])
    watch()
    try await make(web).refreshNow(
      in: context(), now: now
    )
    let sent = await web.sent
    XCTAssertEqual(
      sent.map(\.url?.lastPathComponent),
      ["refresh", "sync", "sync", "sync"]
    )
    XCTAssertEqual(
      sent.first?.httpBody,
      Data("{}".utf8)
    )
    XCTAssertEqual(pauses.waits, [5, 10])
    XCTAssertEqual(
      pauses.seen, ["asked", "asked"]
    )
    XCTAssertEqual(result, "done")
    XCTAssertEqual(
      defaults.double(
        forKey: SyncResult.timeKey
      ),
      now.timeIntervalSinceReferenceDate
        + 15
    )
  }

  /// A new bank Plaid is still getting:
  /// the refreshes go on, saying so, until
  /// it's ready.
  func testPreparingKeepsRefreshing()
    async throws {
    let web = try TestWeb([
      AskWeb.asked(true),
      TestWeb.sync([
        SyncPages.page(preparing: true),
      ]),
      AskWeb.synced(), AskWeb.synced(),
    ])
    watch()
    try await make(web).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(pauses.waits, [5, 10])
    XCTAssertEqual(
      pauses.seen, ["preparing", "asked"]
    )
    XCTAssertEqual(result, "done")
  }

  /// A refresh that fails ends it, first
  /// or later.
  func testFailureStops() async throws {
    let failed = try TestWeb.reply(
      "{}", status: 500
    )
    let first = try TestWeb([
      AskWeb.asked(true), failed,
    ])
    try await make(first).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(result, "failed")
    XCTAssertEqual(pauses.waits, [])
    let later = try TestWeb([
      AskWeb.asked(true),
      AskWeb.synced(),
      failed,
    ])
    try await make(later).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(result, "failed")
    XCTAssertEqual(pauses.waits, [5])
    let sent = await later.sent
    XCTAssertEqual(sent.count, 3)
  }

  /// A token removed while waiting ends
  /// it, and nothing is recorded.
  func testTokenChangeStops()
    async throws {
    let web = try TestWeb([
      AskWeb.asked(true), AskWeb.synced(),
    ])
    let refresher = make(web)
    pauses.during = {
      refresher.removeToken()
    }
    try await refresher.refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(pauses.waits, [5])
    XCTAssertNil(result)
    let sent = await web.sent
    XCTAssertEqual(sent.count, 2)
  }

  /// Asked for again while waiting, it
  /// refreshes without asking the banks
  /// twice.
  func testSecondTapOnlyRefreshes()
    async throws {
    let web = try TestWeb([
      AskWeb.asked(true),
      AskWeb.synced(),
      AskWeb.synced(),
      AskWeb.synced(),
      AskWeb.synced(),
      AskWeb.synced(),
    ])
    let refresher = make(web)
    let context = try context()
    let day = now
    pauses.during = { [pauses] in
      pauses.taps.append(
        Task {
          await refresher.refreshNow(
            in: context, now: day
          )
        }
      )
    }
    await refresher.refreshNow(
      in: context, now: day
    )
    for tap in pauses.taps {
      await tap.value
    }
    XCTAssertEqual(pauses.taps.count, 2)
    let sent = await web.sent
    let asks = sent.filter {
      $0.url?.lastPathComponent
        == "refresh"
    }
    XCTAssertEqual(asks.count, 1)
    XCTAssertEqual(result, "done")
  }
}
