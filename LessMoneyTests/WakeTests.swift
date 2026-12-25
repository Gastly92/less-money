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
