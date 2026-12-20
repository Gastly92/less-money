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
}
