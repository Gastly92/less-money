@testable import LessMoney
import SwiftData
import XCTest

/// A wake iOS cuts off (its task is
/// cancelled): requests stop, none
/// begins, what comes back anyway is
/// dropped, and how the last refresh
/// went stays as it was, until the next
/// one catches up.
@MainActor
final class WakeCutTests: XCTestCase {
  private let rig = WakeRig()
  private var now: Date { rig.now }

  /// A wake that works at `now`, then
  /// one cut off two hours on with its
  /// two requests under way, which then
  /// get these answers.
  private func cutOff(
    sync: TestWeb.Reply,
    ask: TestWeb.Reply
  ) async throws -> (Wake, StallWeb) {
    let web = try StallWeb(
      asks: [AskWeb.asked(false)],
      syncs: [rig.page("t0", cursor: "c1")]
    )
    let woken = try rig.wake(web)
    await woken.run(now: now)
    let later = now + Wake.gap
    let cut = Task {
      await woken.run(now: later)
    }
    await web.wait(for: 2)
    cut.cancel()
    await web.answer("sync", with: sync)
    await web.answer("refresh", with: ask)
    await cut.value
    return (woken, web)
  }

  /// The feed and the settings are as
  /// the wake that worked left them.
  private func assertKept(
    line: UInt = #line
  ) {
    let kept = rig.file.read()
    XCTAssertEqual(
      kept?.updated, now, line: line
    )
    XCTAssertEqual(
      kept?.rows.map(\.payee),
      ["Payee t0"],
      line: line
    )
    XCTAssertNil(kept?.problem, line: line)
    XCTAssertEqual(
      rig.result, "done", line: line
    )
    let defaults = rig.defaults
    XCTAssertEqual(
      defaults.double(
        forKey: SyncResult.timeKey
      ),
      now.timeIntervalSinceReferenceDate,
      line: line
    )
    XCTAssertFalse(
      defaults.bool(
        forKey: SyncResult.unaskedKey
      ),
      line: line
    )
    XCTAssertNil(
      defaults.string(forKey: AskPhase.key),
      line: line
    )
  }

  /// The requests fail as cancelled
  /// ones do; the next wake catches up.
  func testCutOffKeepsTheFeed()
    async throws {
    let stopped = TestWeb.Reply.failure(
      URLError(.cancelled)
    )
    let (woken, web) = try await cutOff(
      sync: stopped, ask: stopped
    )
    assertKept()
    try await web.add(
      asks: [AskWeb.asked(false)],
      syncs: [rig.page("t1", cursor: "c2")]
    )
    let next = now + 2 * Wake.gap
    await woken.run(now: next)
    let caught = rig.file.read()
    XCTAssertEqual(caught?.updated, next)
    XCTAssertEqual(caught?.rows.count, 2)
    XCTAssertNil(caught?.problem)
    XCTAssertEqual(
      rig.begins,
      [now + Wake.gap, next, next + Wake.gap]
    )
  }

  /// Answers that come back all the
  /// same, new transactions and a bank
  /// that couldn't be asked, are
  /// dropped.
  func testCutOffDropsLateAnswers()
    async throws {
    _ = try await cutOff(
      sync: rig.page("t1", cursor: "c2"),
      ask: AskWeb.failed()
    )
    assertKept()
  }

  /// So is a late refusal of the token.
  func testCutOffDropsALateRefusal()
    async throws {
    _ = try await cutOff(
      sync: TestWeb.reply("", status: 401),
      ask: TestWeb.reply("", status: 401)
    )
    assertKept()
  }

  /// Cancelled before it began, a wake
  /// sends nothing.
  func testCutBeforeItBeginsSendsNothing()
    async throws {
    let web = RoutedWeb(asks: [], syncs: [])
    let woken = try rig.wake(web)
    let cut = Task {
      await woken.run(now: now)
    }
    cut.cancel()
    await cut.value
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertNil(rig.result)
    XCTAssertNil(rig.file.read())
  }

  /// So does a timed refresh on its own.
  func testATimedRefreshCutEarly()
    async throws {
    let web = RoutedWeb(asks: [], syncs: [])
    let linked = rig.refresher(web)
    let store = try rig.context()
    let cut = Task {
      await linked.run(
        in: store, now: now, timed: true
      )
    }
    cut.cancel()
    await cut.value
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertNil(rig.result)
  }

  /// Cut off while waiting for the next
  /// refresh, it sends no more, and
  /// keeps what the first one got.
  func testCutWhileWaitingSendsNoMore()
    async throws {
    let web = try RoutedWeb(
      AskWeb.asked(true),
      [rig.page("t0", cursor: "c1")]
    )
    let pause = LongPause()
    let woken = try rig.wake(web) { _ in
      await pause.pause()
    }
    let cut = Task {
      await woken.run(now: now)
    }
    await pause.wait()
    cut.cancel()
    await cut.value
    let syncs = await web.requests(
      to: "sync"
    )
    XCTAssertEqual(syncs.count, 1)
    let feed = rig.file.read()
    XCTAssertEqual(feed?.updated, now)
    XCTAssertEqual(feed?.rows.count, 1)
    XCTAssertEqual(rig.result, "done")
  }

  /// A refresh that joined one a wake
  /// began, then cut off, starts afresh.
  func testAJoinedRefreshStartsAfresh()
    async throws {
    let web = StallWeb()
    let linked = rig.refresher(web)
    let store = try rig.context()
    let cut = Task {
      await linked.run(
        in: store, now: now, timed: true
      )
    }
    await web.wait(for: 1)
    let other = Task {
      await linked.run(in: store, now: now)
    }
    cut.cancel()
    await web.answer(
      "sync",
      with: .failure(URLError(.cancelled))
    )
    await cut.value
    XCTAssertNil(rig.result)
    await web.wait(for: 2)
    try await web.answer(
      "sync",
      with: rig.page("t0", cursor: "c1")
    )
    await other.value
    XCTAssertEqual(rig.result, "done")
  }
}
