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
}
