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
  var during: (@MainActor () -> Void)?

  func pause(_ wait: TimeInterval) {
    waits.append(wait)
    during?()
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

  /// A bank asked a few minutes ago: one
  /// refresh. A call that failed, or a
  /// bank that couldn't be asked: one
  /// refresh, and the screen says so.
  func testNotAskedRefreshesOnce()
    async throws {
    let answers = try [
      (asked(false), "done"),
      (
        TestWeb.reply("{}", status: 500),
        "unasked"
      ),
      (TestWeb.reply("{}"), "unasked"),
      (
        TestWeb.reply("""
          {"items": [{"item": "i0", \
          "error": "reconnect"}]}
          """),
        "unasked"
      ),
    ]
    for (answer, expected) in answers {
      let web = try TestWeb([
        answer, synced(),
      ])
      try await make(web).refreshNow(
        in: context(), now: now
      )
      let sent = await web.sent
      XCTAssertEqual(sent.count, 2)
      XCTAssertEqual(result, expected)
    }
    XCTAssertEqual(pauses.waits, [])
  }

  /// One bank asked and one that couldn't
  /// be: the refreshes follow, then the
  /// screen says a bank wasn't asked.
  func testPartFailedSaysSo()
    async throws {
    let web = try TestWeb([
      TestWeb.reply("""
        {"items": [{"item": "i0", \
        "asked": true}, {"item": "i1", \
        "error": "unavailable"}]}
        """),
      synced(), synced(), synced(),
    ])
    watch()
    try await make(web).refreshNow(
      in: context(), now: now
    )
    XCTAssertEqual(
      pauses.seen, ["asked", "asked"]
    )
    XCTAssertEqual(result, "unasked")
  }

  /// A new bank Plaid is still getting:
  /// the refreshes go on, saying so, until
  /// it's ready.
  func testPreparingKeepsRefreshing()
    async throws {
    let web = try TestWeb([
      asked(true),
      TestWeb.sync([
        SyncPages.page(preparing: true),
      ]),
      synced(), synced(),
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
}

/// The edges: no token, and the app's own
/// pause.
@MainActor
final class AskingEdgeTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "askingEdge.\(UUID())"
  ) ?? .standard

  private var result: String? {
    defaults.string(forKey: SyncResult.key)
  }

  private func make(
    _ web: any Transport,
    record: String?
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(record),
      defaults: defaults,
      transport: web,
      waits: [0.001]
    )
  }

  /// Without a token, nothing is sent.
  func testNoTokenSendsNothing()
    async throws {
    let web = TestWeb([])
    try await make(web, record: nil)
      .refreshNow(in: context(), now: now)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertNil(result)
  }

  /// The app's own pause waits for real.
  func testDefaultPauseWaits()
    async throws {
    let synced = try TestWeb.sync([
      SyncPages.page(),
    ])
    let web = try TestWeb([
      TestWeb.reply("""
        {"items": [{"item": "i0", \
        "asked": true}]}
        """),
      synced, synced,
    ])
    let refresher = make(
      web, record: "https://x.example\nt0"
    )
    try await refresher.refreshNow(
      in: context(), now: now
    )
    let sent = await web.sent
    XCTAssertEqual(sent.count, 3)
    XCTAssertEqual(result, "done")
  }
}
