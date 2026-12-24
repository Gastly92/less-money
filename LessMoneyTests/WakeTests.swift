import BackgroundTasks
@testable import LessMoney
import SwiftData
import XCTest

/// Refreshing through the day: when a
/// wake is asked for, what one does, and
/// one cut off mid-refresh.
@MainActor
final class WakeTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "wake.\(UUID())"
  ) ?? .standard
  private let wakes = FakeWakes()
  /// A new file for each test.
  private let file = FeedFile(
    url: .temporaryDirectory
      .appending(path: UUID().uuidString)
  )

  private func refresher(
    _ web: any Transport,
    record: String? =
      "https://x.example\nt0"
  ) -> Refresher {
    defaults.set(
      true, forKey: WidgetFeed.onKey
    )
    return Refresher(
      tokens: MemoryTokens(record),
      defaults: defaults,
      transport: web,
      waits: [0.001, 0.001, 0.001]
    )
  }

  private func wake(
    _ web: any Transport,
    record: String? =
      "https://x.example\nt0"
  ) throws -> Wake {
    try Wake(
      refresh: WidgetRefresh(
        refresher: refresher(
          web, record: record
        ),
        writer: FeedWriter(store: file),
        defaults: defaults,
        context: context()
      ),
      scheduler: wakes
    )
  }

  /// One bank's page with a transaction.
  private func page(
    _ entry: String,
    cursor: String
  ) throws -> TestWeb.Reply {
    try TestWeb.sync([
      SyncPages.page(
        accounts: [SyncPages.account("a0")],
        added: [SyncPages.entry(entry)],
        cursor: cursor
      ),
    ])
  }

  /// When the wakes asked for may begin.
  private var begins: [Date?] {
    wakes.asked.map(\.earliestBeginDate)
  }

  func testPlansAWakeAfterTheGap() {
    let planned = Wake.plan(
      for: refresher(NoNetwork()),
      from: now,
      with: wakes
    )
    XCTAssertTrue(planned)
    XCTAssertEqual(
      wakes.asked.map(\.identifier),
      [Wake.id]
    )
    XCTAssertEqual(begins, [now + 7200])
  }

  func testNoWakeWithTheWidgetOff() {
    let linked = refresher(NoNetwork())
    defaults.set(
      false, forKey: WidgetFeed.onKey
    )
    XCTAssertFalse(
      Wake.plan(
        for: linked, from: now, with: wakes
      )
    )
    XCTAssertTrue(wakes.asked.isEmpty)
  }

  func testNoWakeWithoutAToken() {
    XCTAssertFalse(
      Wake.plan(
        for: refresher(
          NoNetwork(), record: nil
        ),
        from: now,
        with: wakes
      )
    )
    XCTAssertTrue(wakes.asked.isEmpty)
  }

  /// iOS may refuse (the simulator
  /// does): nothing else changes.
  func testARefusedWakeIsIgnored() {
    wakes.refuses = true
    XCTAssertTrue(
      Wake.plan(
        for: refresher(NoNetwork()),
        from: now,
        with: wakes
      )
    )
  }

  /// A wake asks for the next one and
  /// refreshes as the widget's button
  /// does.
  func testAWakeRefreshes() async throws {
    let web = try RoutedWeb(
      AskWeb.asked(false),
      [page("t0", cursor: "c1")]
    )
    try await wake(web).run(now: now)
    XCTAssertEqual(
      begins, [now + Wake.gap]
    )
    let feed = file.read()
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
    let woken = try wake(web)
    defaults.set(
      false, forKey: WidgetFeed.onKey
    )
    await woken.run(now: now)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertTrue(wakes.asked.isEmpty)
    XCTAssertNil(file.read())
  }

  /// iOS says time is up mid-refresh:
  /// the requests stop, the feed keeps
  /// its rows and the time a refresh
  /// last got everything, nothing says
  /// a refresh failed, and the next
  /// wake catches up.
  func testAWakeCutOffKeepsTheFeed()
    async throws {
    let web = try StallWeb(
      asks: [AskWeb.asked(false)],
      syncs: [page("t0", cursor: "c1")]
    )
    let woken = try wake(web)
    await woken.run(now: now)
    let cut = Task {
      await woken.run(now: now + Wake.gap)
    }
    await web.wait(for: 2)
    cut.cancel()
    await cut.value
    let kept = file.read()
    XCTAssertEqual(kept?.updated, now)
    XCTAssertEqual(
      kept?.rows.map(\.payee), ["Payee t0"]
    )
    XCTAssertNil(kept?.problem)
    XCTAssertEqual(
      defaults.string(
        forKey: SyncResult.key
      ),
      "done"
    )
    XCTAssertFalse(
      defaults.bool(
        forKey: SyncResult.unaskedKey
      )
    )
    XCTAssertNil(
      defaults.string(forKey: AskPhase.key)
    )
    try await web.add(
      asks: [AskWeb.asked(false)],
      syncs: [page("t1", cursor: "c2")]
    )
    let next = now + 2 * Wake.gap
    await woken.run(now: next)
    let caught = file.read()
    XCTAssertEqual(caught?.updated, next)
    XCTAssertEqual(caught?.rows.count, 2)
    XCTAssertNil(caught?.problem)
    XCTAssertEqual(
      begins,
      [now + Wake.gap, next, next + Wake.gap]
    )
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
