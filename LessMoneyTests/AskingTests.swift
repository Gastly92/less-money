@testable import LessMoney
import SwiftData
import XCTest

/// The pauses a refresh took, and what a
/// test does during each.
@MainActor
final class Pauses {
  private(set) var waits: [TimeInterval] = []
  /// What a test noted during them.
  var seen: [String?] = []
  var taps: [Task<Void, Never>] = []
  var during: @MainActor () -> Void = {}

  func pause(_ wait: TimeInterval) {
    waits.append(wait)
    during()
  }
}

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
    _ web: any Transport,
    token: String? = "t0"
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(
        token.map {
          "https://x.example\n\($0)"
        }
      ),
      defaults: defaults,
      transport: web,
      waits: [5, 10]
    ) { [pauses] in
      await pauses.pause($0)
    }
  }

  /// The backend's answer when it asked a
  /// bank, or didn't.
  private func asked(
    _ asked: Bool
  ) throws -> TestWeb.Reply {
    try TestWeb.reply("""
      {"items": [{"item": "i0", \
      "asked": \(asked)}]}
      """)
  }

  private func synced()
    throws -> TestWeb.Reply {
    try TestWeb.sync([SyncPages.page()])
  }

  /// Asked first, then a refresh, then one
  /// more after each wait, saying so
  /// meanwhile.
  func testAskedRefreshesAgain()
    async throws {
    let web = try TestWeb([
      asked(true), synced(), synced(),
      synced(),
    ])
    pauses.during = { [pauses, defaults] in
      pauses.seen.append(
        defaults.string(
          forKey: SyncResult.key
        )
      )
    }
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

  /// A bank asked a few minutes ago, or a
  /// call that failed: one refresh.
  func testNotAskedRefreshesOnce()
    async throws {
    let answers = try [
      asked(false),
      TestWeb.reply("{}", status: 500),
      TestWeb.reply("{}"),
    ]
    for answer in answers {
      let web = try TestWeb([
        answer, synced(),
      ])
      try await make(web).refreshNow(
        in: context(), now: now
      )
      let sent = await web.sent
      XCTAssertEqual(sent.count, 2)
      XCTAssertEqual(result, "done")
    }
    XCTAssertEqual(pauses.waits, [])
  }

  /// A refresh that fails ends it, first
  /// or later.
  func testFailureStops() async throws {
    let failed = try TestWeb.reply(
      "{}", status: 500
    )
    let first = try TestWeb([
      asked(true), failed,
    ])
    try await make(first).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(result, "failed")
    XCTAssertEqual(pauses.waits, [])
    let later = try TestWeb([
      asked(true), synced(), failed,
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
      asked(true), synced(),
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
      asked(true), synced(), synced(),
      synced(), synced(), synced(),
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

  /// Without a token, nothing is sent.
  func testNoTokenSendsNothing()
    async throws {
    let web = TestWeb([])
    try await make(web, token: nil)
      .refreshNow(in: context(), now: now)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertNil(result)
  }

  /// The app's own pause waits for real.
  func testDefaultPauseWaits()
    async throws {
    let web = try TestWeb([
      asked(true), synced(), synced(),
    ])
    let refresher = Refresher(
      tokens: MemoryTokens(
        "https://x.example\nt0"
      ),
      defaults: defaults,
      transport: web,
      waits: [0.001]
    )
    try await refresher.refreshNow(
      in: context(), now: now
    )
    let sent = await web.sent
    XCTAssertEqual(sent.count, 3)
    XCTAssertEqual(result, "done")
  }
}
