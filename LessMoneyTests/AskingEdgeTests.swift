@testable import LessMoney
import SwiftData
import XCTest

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

  private var phase: String? {
    defaults.string(forKey: AskPhase.key)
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
    let web = try RoutedWeb(
      AskWeb.asked(true), [synced, synced]
    )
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

  /// From the tap, the screen says the
  /// banks are being asked. If the token
  /// changes meanwhile, the old backend's
  /// answers are dropped: no warning, no
  /// further refreshes, nothing stored.
  func testAnswerAfterTokenChange()
    async throws {
    let web = HeldWeb()
    let refresher = make(
      web, record: "https://x.example\nt0"
    )
    let context = try context()
    let day = now
    let tap = Task {
      await refresher.refreshNow(
        in: context, now: day
      )
    }
    // Asking and the first refresh go
    // out together, in either order.
    await web.wait(for: 2)
    XCTAssertEqual(phase, "asking")
    let sent = await web.sent
    let ask = sent.firstIndex {
      $0.url?.lastPathComponent
        == "refresh"
    } ?? 0
    XCTAssertTrue(
      refresher.save(
        token: "t1",
        address: "https://y.example"
      )
    )
    try await web.answer(
      ask,
      with: AskWeb.failed(asked: true)
    )
    try await web.answer(
      1 - ask, with: AskWeb.synced()
    )
    await tap.value
    let after = await web.sent
    XCTAssertEqual(
      after.map { $0.url?.host() },
      ["x.example", "x.example"]
    )
    XCTAssertNil(result)
    XCTAssertNil(phase)
    XCTAssertFalse(
      defaults.bool(
        forKey: SyncResult.unaskedKey
      )
    )
  }

  /// Once the banks answer, the screen
  /// says a refresh is going while the
  /// first one is, and nothing through
  /// those that follow.
  func testAnswerShowsBeforeSync()
    async throws {
    let web = HeldWeb()
    let refresher = make(
      web, record: "https://x.example\nt0"
    )
    let context = try context()
    let day = now
    let answered = XCTKVOExpectation(
      keyPath: AskPhase.key,
      object: defaults,
      expectedValue: "refreshing"
    )
    let tap = Task {
      await refresher.refreshNow(
        in: context, now: day
      )
    }
    await web.wait(for: 2)
    XCTAssertEqual(phase, "asking")
    let sent = await web.sent
    let ask = sent.firstIndex {
      $0.url?.lastPathComponent
        == "refresh"
    } ?? 0
    try await web.answer(
      ask, with: AskWeb.asked(true)
    )
    await fulfillment(
      of: [answered], timeout: 5
    )
    XCTAssertNil(result)
    try await web.answer(
      1 - ask, with: AskWeb.synced()
    )
    await web.wait(for: 3)
    XCTAssertEqual(phase, "asked")
    try await web.answer(
      2, with: AskWeb.synced()
    )
    await tap.value
    XCTAssertEqual(result, "done")
    XCTAssertNil(phase)
  }

  /// With no bank newly asked, nothing
  /// follows, but the screen says a
  /// refresh is going until the first
  /// one, still out, ends.
  func testNoAskStillSaysRefreshing()
    async throws {
    let web = HeldWeb()
    let refresher = make(
      web, record: "https://x.example\nt0"
    )
    let context = try context()
    let day = now
    let answered = XCTKVOExpectation(
      keyPath: AskPhase.key,
      object: defaults,
      expectedValue: "refreshing"
    )
    let tap = Task {
      await refresher.refreshNow(
        in: context, now: day
      )
    }
    await web.wait(for: 2)
    let sent = await web.sent
    let ask = sent.firstIndex {
      $0.url?.lastPathComponent
        == "refresh"
    } ?? 0
    try await web.answer(
      ask, with: AskWeb.asked(false)
    )
    await fulfillment(
      of: [answered], timeout: 5
    )
    XCTAssertNil(result)
    try await web.answer(
      1 - ask, with: AskWeb.synced()
    )
    await tap.value
    XCTAssertEqual(result, "done")
    XCTAssertNil(phase)
    let after = await web.sent
    XCTAssertEqual(after.count, 2)
  }

  /// An app closed while asking leaves the
  /// phase behind: a new launch drops it
  /// at once. Its own refresh says it's
  /// going until it ends.
  func testLaunchDropsStalePhase()
    async throws {
    defaults.set(
      AskPhase.asking.rawValue,
      forKey: AskPhase.key
    )
    let web = HeldWeb()
    let refresher = make(
      web, record: "https://x.example\nt0"
    )
    XCTAssertNil(phase)
    let context = try context()
    let day = now
    let opened = Task {
      await refresher.run(
        in: context, now: day
      )
    }
    await web.wait(for: 1)
    XCTAssertEqual(phase, "refreshing")
    try await web.answer(
      0, with: AskWeb.synced()
    )
    await opened.value
    XCTAssertNil(phase)
    XCTAssertEqual(result, "done")
  }
}
