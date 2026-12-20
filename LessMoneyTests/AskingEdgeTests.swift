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

  /// The token changed while the banks
  /// were being asked: the old backend's
  /// answer is dropped, and the refresh
  /// goes to the new one.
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
    await web.wait(for: 1)
    XCTAssertTrue(
      refresher.save(
        token: "t1",
        address: "https://y.example"
      )
    )
    try await web.answer(
      0, with: AskWeb.failed(asked: true)
    )
    await web.wait(for: 2)
    try await web.answer(
      1, with: AskWeb.synced()
    )
    await tap.value
    let sent = await web.sent
    XCTAssertEqual(
      sent.map(\.url?.absoluteString),
      [
        "https://x.example/api/refresh",
        "https://y.example/api/sync",
      ]
    )
    XCTAssertEqual(result, "done")
    XCTAssertFalse(
      defaults.bool(
        forKey: SyncResult.unaskedKey
      )
    )
  }
}
