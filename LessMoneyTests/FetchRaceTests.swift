@testable import LessMoney
import XCTest

/// The app changing things while the
/// widget's fetch waits for its rows:
/// what comes back is dropped, and the
/// banks aren't asked.
@MainActor
final class FetchRaceTests: XCTestCase {
  private let rig = FetchRig()
  private var now: Date { rig.now }

  /// Starts a fetch, makes `change` once
  /// its first request is out, then
  /// answers it with a transaction.
  private func fetch(
    then change: (Task<Date?, Never>)
      throws -> Void
  ) async throws -> [URLRequest] {
    try rig.app(age: FeedFetch.gap)
    try rig.seen()
    rig.paced(FeedFetch.gap)
    let web = HeldWeb()
    let fetch = rig.fetch(web)
    let time = now
    let job = Task {
      await fetch.run(now: time)
    }
    await web.wait(for: 1)
    try change(job)
    try await web.answer(
      0,
      with: FetchRig.recent(
        [FetchRig.line("t0")]
      )
    )
    let next = await job.value
    XCTAssertEqual(
      next, now + FeedFetch.gap
    )
    XCTAssertNil(rig.fetches.read()?.feed)
    return await web.sent
  }

  func testTurnedOffMidFetch()
    async throws {
    let sent = try await fetch { _ in
      try rig.app(age: 0, isOn: false)
    }
    XCTAssertEqual(sent.count, 1)
  }

  func testDetailsHiddenMidFetch()
    async throws {
    let sent = try await fetch { _ in
      try rig.app(age: 0, hides: true)
    }
    XCTAssertEqual(sent.count, 1)
  }

  /// Another token saved (the app's feed
  /// then names it), one removed, or the
  /// feed gone.
  func testTokenChangedMidFetch()
    async throws {
    var sent = try await fetch { _ in
      try rig.feeds.write(
        rig.feed(age: 0, setup: "s1")
      )
    }
    XCTAssertEqual(sent.count, 1)
    sent = try await fetch { _ in
      rig.record =
        "https://b.example\nother"
    }
    XCTAssertEqual(sent.count, 1)
    rig.record =
      "https://api.example\ntest-token"
    sent = try await fetch { _ in
      rig.record = nil
    }
    XCTAssertEqual(sent.count, 1)
    rig.record =
      "https://api.example\ntest-token"
    sent = try await fetch { _ in
      try rig.feeds.clear()
    }
    XCTAssertEqual(sent.count, 1)
  }

  func testCancelledMidFetch()
    async throws {
    let sent = try await fetch { job in
      job.cancel()
    }
    XCTAssertEqual(sent.count, 1)
  }

  /// With nothing changed, the rows are
  /// kept and the banks asked.
  func testUnchangedKeepsTheRows()
    async throws {
    try rig.app(age: FeedFetch.gap)
    try rig.seen()
    let web = HeldWeb()
    let fetch = rig.fetch(web)
    let time = now
    let job = Task {
      await fetch.run(now: time)
    }
    await web.wait(for: 1)
    try await web.answer(
      0,
      with: FetchRig.recent(
        [FetchRig.line("t0")]
      )
    )
    await web.wait(for: 2)
    try await web.answer(
      1, with: TestWeb.reply("{}")
    )
    _ = await job.value
    XCTAssertEqual(
      rig.fetches.read()?.feed?.rows.count,
      1
    )
  }
}
