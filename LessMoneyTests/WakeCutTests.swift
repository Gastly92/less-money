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
  /// get these answers. With `warned`,
  /// the first left a warning that a
  /// bank couldn't be asked.
  private func cutOff(
    sync: TestWeb.Reply,
    ask: TestWeb.Reply,
    warned: Bool = false
  ) async throws -> (Wake, StallWeb) {
    let web = try StallWeb(
      asks: [AskWeb.asked(false)],
      syncs: [rig.page("t0", cursor: "c1")]
    )
    let woken = try rig.wake(web)
    await woken.run(now: now)
    rig.defaults.set(
      warned,
      forKey: SyncResult.unaskedKey
    )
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
    warned: Bool = false,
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
    XCTAssertEqual(
      defaults.bool(
        forKey: SyncResult.unaskedKey
      ),
      warned,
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

  /// So is a late refusal of the token,
  /// and the warning the last refresh
  /// left stays.
  func testCutOffDropsALateRefusal()
    async throws {
    _ = try await cutOff(
      sync: TestWeb.reply("", status: 401),
      ask: TestWeb.reply("", status: 401),
      warned: true
    )
    assertKept(warned: true)
  }

  /// A warning stays too when the
  /// answers come back all the same.
  func testCutOffKeepsTheWarning()
    async throws {
    _ = try await cutOff(
      sync: rig.page("t1", cursor: "c2"),
      ask: AskWeb.asked(true),
      warned: true
    )
    assertKept(warned: true)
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

  /// Cancelled just as its two requests
  /// are about to begin, neither is
  /// sent.
  func testCutAsRequestsBeginSendsNone()
    async throws {
    let web = RoutedWeb(asks: [], syncs: [])
    let woken = try rig.wake(web)
    let cut = Task {
      await woken.run(now: now)
    }
    // The phase is noted right before
    // the requests' tasks are made.
    let watch = rig.defaults.observe(
      \.bankAsk, options: [.new]
    ) { _, change in
      if change.newValue == "asking" {
        cut.cancel()
      }
    }
    await cut.value
    watch.invalidate()
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertNil(rig.result)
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

  /// A refresh the app began isn't a
  /// wake's to stop or to wait for: a
  /// wake cut off beside it leaves it
  /// running, and its answer counts.
  func testAWakeLeavesAnotherRefresh()
    async throws {
    let web = StallWeb()
    let linked = rig.refresher(web)
    let store = try rig.context()
    let app = Task {
      await linked.run(in: store, now: now)
    }
    await web.wait(for: 1)
    let cut = Task {
      await linked.run(
        in: store, now: now, timed: true
      )
    }
    cut.cancel()
    await cut.value
    try await web.answer(
      "sync",
      with: rig.page("t0", cursor: "c1")
    )
    await app.value
    XCTAssertEqual(rig.result, "done")
    let stored = try store.fetchCount(
      FetchDescriptor<Entry>()
    )
    XCTAssertEqual(stored, 1)
  }
}
