@testable import LessMoney
import SwiftData
import XCTest

/// Asking the banks again when the backend
/// answers, but couldn't reach one: it says
/// so in an answer that worked (200).
@MainActor
final class AskRetryTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "askRetry.\(UUID())"
  ) ?? .standard
  private let pauses = Pauses()

  /// The backend's answer about each bank,
  /// in order: an error, or whether it was
  /// asked.
  private func answer(
    _ banks: String...
  ) throws -> TestWeb.Reply {
    let items = banks.enumerated().map {
      let value = ["true", "false"]
        .contains($1)
        ? "\"asked\": \($1)"
        : "\"error\": \"\($1)\""
      return """
        {"item": "i\($0)", \(value)}
        """
    }
    return try TestWeb.reply("""
      {"items": [\(
        items.joined(separator: ",")
      )]}
      """)
  }

  /// Refreshes on demand with these answers
  /// about the banks: gives the waits, and
  /// whether it says one wasn't asked.
  private func refresh(
    _ asks: [TestWeb.Reply]
  ) async throws -> ([Double], Bool) {
    let web = try RoutedWeb(
      asks: asks,
      syncs: [
        AskWeb.synced(), AskWeb.synced(),
      ]
    )
    let refresher = Refresher(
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
    try await refresher.refreshNow(
      in: context(), now: now
    )
    let sent = await web.requests(
      to: "refresh"
    )
    XCTAssertEqual(sent.count, asks.count)
    return (
      pauses.waits,
      defaults.bool(
        forKey: SyncResult.unaskedKey
      )
    )
  }

  /// The bank is reached on the next try:
  /// no warning, and the refreshes follow.
  func testRecovers() async throws {
    let (waits, unasked) =
      try await refresh([
        answer("unavailable"),
        answer("true"),
      ])
    XCTAssertEqual(waits, [1, 5])
    XCTAssertFalse(unasked)
  }

  /// A bank already asked is skipped the
  /// next time, and still counts.
  func testKeepsTheBankAsked()
    async throws {
    let (waits, unasked) =
      try await refresh([
        answer("true", "unavailable"),
        answer("false", "true"),
      ])
    XCTAssertEqual(waits, [1, 5])
    XCTAssertFalse(unasked)
  }

  /// Still not reached after every try: it
  /// says so, and the bank that was asked
  /// gets its refreshes.
  func testKeepsFailing() async throws {
    let (waits, unasked) =
      try await refresh([
        answer("true", "unavailable"),
        answer("false", "unavailable"),
        answer("false", "unavailable"),
      ])
    XCTAssertEqual(waits, [1, 3, 5])
    XCTAssertTrue(unasked)
  }

  /// Skipped after an error, the bank may
  /// have been asked or not: refreshes
  /// follow, and the warning stays.
  func testSkippedIsNoProof()
    async throws {
    let (waits, unasked) =
      try await refresh([
        answer("unavailable"),
        answer("false"),
      ])
    XCTAssertEqual(waits, [1, 5])
    XCTAssertTrue(unasked)
  }

  /// A bank that wants its sign-in isn't
  /// asked again: that can't help.
  func testSignInIsNotRetried()
    async throws {
    let (waits, unasked) =
      try await refresh([
        answer("reconnect"),
      ])
    XCTAssertEqual(waits, [])
    XCTAssertTrue(unasked)
  }

  /// A later try that gets no answer keeps
  /// what the first one did.
  func testLostAfterAnAnswer()
    async throws {
    let lost = TestWeb.Reply.failure(
      URLError(.networkConnectionLost)
    )
    let (waits, unasked) =
      try await refresh([
        answer("true", "unavailable"),
        lost, lost,
      ])
    XCTAssertEqual(waits, [1, 3, 5])
    XCTAssertTrue(unasked)
  }
}
