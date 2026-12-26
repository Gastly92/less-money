import BackgroundTasks
@testable import LessMoney
import XCTest

/// Refreshing through the day: when a
/// wake is asked for and what one does.
/// One cut off is in `WakeCutTests`.
@MainActor
final class WakeTests: XCTestCase {
  private let rig = WakeRig()
  private var now: Date { rig.now }

  func testPlansAWakeAfterTheGap() {
    let planned = Wake.plan(
      for: rig.refresher(NoNetwork()),
      from: now,
      with: rig.wakes
    )
    XCTAssertTrue(planned)
    XCTAssertEqual(
      rig.wakes.asked.map(\.identifier),
      [Wake.id]
    )
    XCTAssertEqual(
      rig.begins, [now + 7200]
    )
  }

  func testNoWakeWithTheWidgetOff() {
    let linked = rig.refresher(NoNetwork())
    rig.defaults.set(
      false, forKey: WidgetFeed.onKey
    )
    XCTAssertFalse(
      Wake.plan(
        for: linked,
        from: now,
        with: rig.wakes
      )
    )
    XCTAssertTrue(rig.wakes.asked.isEmpty)
  }

  func testNoWakeWithoutAToken() {
    XCTAssertFalse(
      Wake.plan(
        for: rig.refresher(
          NoNetwork(), record: nil
        ),
        from: now,
        with: rig.wakes
      )
    )
    XCTAssertTrue(rig.wakes.asked.isEmpty)
  }

  /// iOS may refuse (the simulator
  /// does): nothing else changes.
  func testARefusedWakeIsIgnored() {
    rig.wakes.refuses = true
    XCTAssertTrue(
      Wake.plan(
        for: rig.refresher(NoNetwork()),
        from: now,
        with: rig.wakes
      )
    )
  }

  /// A wake asks for the next one and
  /// refreshes as the widget's button
  /// does.
  func testAWakeRefreshes() async throws {
    let web = try RoutedWeb(
      AskWeb.asked(false),
      [rig.page("t0", cursor: "c1")]
    )
    try await rig.wake(web).run(now: now)
    XCTAssertEqual(
      rig.begins, [now + Wake.gap]
    )
    let feed = rig.file.read()
    XCTAssertEqual(feed?.updated, now)
    XCTAssertEqual(
      feed?.rows.map(\.payee), ["Payee t0"]
    )
    let asks = await web.requests(
      to: "refresh"
    )
    XCTAssertEqual(asks.count, 1)
    // The feed names the saved token by
    // its made-up ID.
    XCTAssertNotNil(feed?.setup)
    XCTAssertEqual(
      feed?.setup,
      rig.defaults.string(
        forKey: WidgetFeed.setupKey
      )
    )
  }

  /// A wake that can't claim its turn
  /// (the lock is held) sends nothing.
  func testAWakeWithoutAClaimDoesNothing()
    async throws {
    let path = try XCTUnwrap(
      rig.fetches.lock?.path
    )
    let held = open(
      path, O_CREAT | O_RDWR, 0o644
    )
    defer { close(held) }
    XCTAssertEqual(flock(held, LOCK_EX), 0)
    let web = RoutedWeb(asks: [], syncs: [])
    try await rig.wake(web).run(now: now)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertEqual(flock(held, LOCK_UN), 0)
  }

  /// The widget's own fetch and the wakes
  /// share one pace: a wake within two
  /// hours of the widget's try sends
  /// nothing but still asks for the next,
  /// and one that runs, even if it
  /// fails, makes the widget wait.
  func testWakesAndTheWidgetShareAPace()
    async throws {
    XCTAssertTrue(
      rig.fetches.claim(
        now - 600, every: Wake.gap
      )
    )
    let web = RoutedWeb(asks: [], syncs: [])
    let woken = try rig.wake(web)
    await woken.run(now: now)
    var sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertEqual(
      rig.begins, [now + Wake.gap]
    )
    let later = now - 600 + Wake.gap
    await woken.run(now: later)
    sent = await web.sent
    XCTAssertFalse(sent.isEmpty)
    XCTAssertEqual(
      rig.fetches.paced, later
    )
    // The widget, ten minutes on.
    let app = WidgetFeed(
      isOn: true,
      updated: now - Wake.gap * 3,
      rows: [],
      detail: .shown,
      setup: "s0"
    )
    try rig.file.write(app)
    rig.fetches.write(
      Fetched(seen: Fetched.stamp(of: app))
    )
    let quiet = TestWeb([])
    let fetch = FeedFetch(
      feeds: rig.file,
      fetches: rig.fetches,
      record: { "https://x.example\nt0" },
      transport: quiet
    )
    let next = await fetch.run(
      now: later + 600
    )
    XCTAssertEqual(
      next, later + FeedFetch.gap
    )
    let asked = await quiet.sent
    XCTAssertTrue(asked.isEmpty)
  }

  /// With the widget off a wake sends
  /// nothing and asks for no other.
  func testAWakeNotWantedDoesNothing()
    async throws {
    let web = RoutedWeb(asks: [], syncs: [])
    let woken = try rig.wake(web)
    rig.defaults.set(
      false, forKey: WidgetFeed.onKey
    )
    await woken.run(now: now)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertTrue(rig.wakes.asked.isEmpty)
    XCTAssertNil(rig.file.read())
  }

  /// iOS runs only tasks the app's
  /// Info.plist names, with the
  /// background mode on.
  func testInfoNamesTheTask() {
    let info = Bundle.main
    let names = info.object(
      forInfoDictionaryKey:
        "BGTaskSchedulerPermittedIdentifiers"
    )
    XCTAssertEqual(
      names as? [String], [Wake.id]
    )
    let modes = info.object(
      forInfoDictionaryKey:
        "UIBackgroundModes"
    )
    XCTAssertEqual(
      modes as? [String], ["fetch"]
    )
  }
}
