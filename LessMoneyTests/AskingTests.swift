@testable import LessMoney
import SwiftData
import XCTest

/// A refresh on demand: the banks asked
/// along with the first refresh, further
/// refreshes while Plaid fetches, and what
/// stops them.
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

  private var phase: String? {
    defaults.string(forKey: AskPhase.key)
  }

  /// Notes the result and where asking
  /// stands during each pause.
  private func watch() {
    pauses.during = { [pauses, defaults] in
      let keys = [
        SyncResult.key, AskPhase.key,
      ]
      pauses.seen.append(
        keys
          .compactMap(
            defaults.string(forKey:)
          )
          .joined(separator: ", ")
      )
    }
  }

  /// Asked along with a refresh, then one
  /// more after each wait, saying so
  /// meanwhile and no longer.
  func testAskedRefreshesAgain()
    async throws {
    let web = try RoutedWeb(
      AskWeb.asked(true),
      [
        AskWeb.synced(),
        AskWeb.synced(),
        AskWeb.synced(),
      ]
    )
    watch()
    try await make(web).refreshNow(
      in: context(), now: now
    )
    let asks = await web
      .requests(to: "refresh")
    XCTAssertEqual(
      asks.map(\.httpBody),
      [Data("{}".utf8)]
    )
    let syncs = await web
      .requests(to: "sync")
    XCTAssertEqual(syncs.count, 3)
    XCTAssertEqual(pauses.waits, [5, 10])
    XCTAssertEqual(
      pauses.seen,
      ["done, asked", "done, asked"]
    )
    XCTAssertEqual(result, "done")
    XCTAssertNil(phase)
    XCTAssertEqual(
      defaults.double(
        forKey: SyncResult.timeKey
      ),
      now.timeIntervalSinceReferenceDate
        + 15
    )
  }

  /// A pull down is over once the first
  /// refresh is; the rest follow on
  /// their own.
  func testAPullEndsWithTheFirstRefresh()
    async throws {
    let page = try AskWeb.synced()
    let web = try RoutedWeb(
      AskWeb.asked(true), [page, page, page]
    )
    let held = expectation(
      description: "first wait"
    )
    let later = expectation(
      description: "last wait"
    )
    let (held5, gate) = AsyncStream
      .makeStream(of: Void.self)
    let refresher = Refresher(
      tokens: MemoryTokens(
        "https://x.example\nt0"
      ),
      defaults: defaults,
      transport: web,
      waits: [5, 10]
    ) { wait in
      guard wait == 5 else {
        later.fulfill()
        return
      }
      held.fulfill()
      for await _ in held5 {
        break
      }
    }
    try await refresher.pulled(
      in: context(), now: now
    )
    await fulfillment(
      of: [held], timeout: 5
    )
    XCTAssertEqual(result, "done")
    let first = await web.sent
    XCTAssertEqual(first.count, 2)
    gate.yield()
    await fulfillment(
      of: [later], timeout: 5
    )
    await refresher.session?.value
    let syncs = await web
      .requests(to: "sync")
    XCTAssertEqual(syncs.count, 3)
    XCTAssertNil(phase)
  }

  /// A new bank Plaid is still getting:
  /// the refreshes go on, saying so, until
  /// it's ready.
  func testPreparingKeepsRefreshing()
    async throws {
    let web = try RoutedWeb(
      AskWeb.asked(true),
      [
        TestWeb.sync([
          SyncPages.page(preparing: true),
        ]),
        AskWeb.synced(),
        AskWeb.synced(),
      ]
    )
    watch()
    try await make(web).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(pauses.waits, [5, 10])
    XCTAssertEqual(
      pauses.seen,
      ["preparing, asked", "done, asked"]
    )
    XCTAssertEqual(result, "done")
  }

  /// A refresh that fails ends it, first
  /// or later.
  func testFailureStops() async throws {
    let failed = try TestWeb.reply(
      "{}", status: 500
    )
    let first = try RoutedWeb(
      AskWeb.asked(true), [failed]
    )
    try await make(first).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(result, "failed")
    XCTAssertNil(phase)
    XCTAssertEqual(pauses.waits, [])
    let later = try RoutedWeb(
      AskWeb.asked(true),
      [AskWeb.synced(), failed]
    )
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
    let web = try RoutedWeb(
      AskWeb.asked(true), [AskWeb.synced()]
    )
    let refresher = make(web)
    pauses.during = {
      refresher.removeToken()
    }
    try await refresher.refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(pauses.waits, [5])
    XCTAssertNil(result)
    XCTAssertNil(phase)
    let sent = await web.sent
    XCTAssertEqual(sent.count, 2)
  }

  /// Asked for again while waiting, it
  /// refreshes without asking the banks
  /// twice.
  func testSecondTapOnlyRefreshes()
    async throws {
    let web = try RoutedWeb(
      AskWeb.asked(true),
      Array(
        repeating: AskWeb.synced(),
        count: 5
      )
    )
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
    let asks = await web
      .requests(to: "refresh")
    XCTAssertEqual(asks.count, 1)
    XCTAssertEqual(result, "done")
  }
}
