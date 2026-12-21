@testable import LessMoney
import SwiftData
import XCTest

/// The widget's refresh button: a refresh
/// that works saves a new feed, one that
/// fails keeps the last time and says so,
/// and without a token nothing changes.
@MainActor
final class WidgetRefreshTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "widgetRefresh.\(UUID())"
  ) ?? .standard
  private var reloads = 0
  /// A new file for each test.
  private let file = FeedFile(
    url: .temporaryDirectory
      .appending(path: UUID().uuidString)
  )

  private func refresh(
    _ web: any Transport,
    record: String? =
      "https://x.example\nt0",
    store: (any FeedStore)? = nil
  ) throws -> WidgetRefresh {
    defaults.set(
      true, forKey: WidgetFeed.onKey
    )
    return try WidgetRefresh(
      refresher: Refresher(
        tokens: MemoryTokens(record),
        defaults: defaults,
        transport: web,
        waits: [0.001, 0.001, 0.001]
      ),
      writer: FeedWriter(
        store: store ?? file
      ) { self.reloads += 1 },
      defaults: defaults,
      context: context()
    )
  }

  /// A backend that gives these
  /// refreshes in turn. Asking the banks
  /// gets `asks`, or fails with none:
  /// then no further refreshes follow.
  private func backend(
    _ syncs: [TestWeb.Reply],
    asks: [TestWeb.Reply] = []
  ) -> RoutedWeb {
    RoutedWeb(asks: asks, syncs: syncs)
  }

  /// One bank's page with an account and
  /// a transaction.
  private func synced() throws
    -> TestWeb.Reply {
    try TestWeb.sync([
      SyncPages.page(
        accounts: [SyncPages.account("a0")],
        added: [SyncPages.entry("t0")]
      ),
    ])
  }

  func testSavesWhatItFetched()
    async throws {
    let web = try backend([synced()])
    try await refresh(web).run(now: now)
    let feed = file.read()
    XCTAssertEqual(feed?.updated, now)
    XCTAssertEqual(
      feed?.rows.map(\.payee), ["Payee t0"]
    )
    XCTAssertNil(feed?.problem)
    XCTAssertEqual(reloads, 1)
    XCTAssertFalse(
      defaults.bool(
        forKey: WidgetFeed.unsavedKey
      )
    )
  }

  /// The button asks the banks too; once
  /// one was asked, `rounds` refreshes
  /// follow, each saved for the widget.
  func testAsksTheBanksAndFollowsUp()
    async throws {
    let later = try TestWeb.sync([
      SyncPages.page(
        added: [SyncPages.entry("t1")],
        cursor: "c2"
      ),
    ])
    let web = try backend(
      [synced(), later, AskWeb.synced()],
      asks: [AskWeb.asked(true)]
    )
    try await refresh(web).run(now: now)
    let asks = await web.requests(
      to: "refresh"
    )
    let syncs = await web.requests(
      to: "sync"
    )
    XCTAssertEqual(asks.count, 1)
    XCTAssertEqual(
      syncs.count, 1 + WidgetRefresh.rounds
    )
    XCTAssertEqual(reloads, syncs.count)
    XCTAssertEqual(
      file.read()?.rows.count, 2
    )
    XCTAssertNil(
      defaults.string(forKey: AskPhase.key)
    )
  }

  /// The widget's settings apply.
  func testHidesDetailsWhenSet()
    async throws {
    let web = try backend([synced()])
    let button = try refresh(web)
    defaults.set(
      true, forKey: WidgetFeed.hidesKey
    )
    await button.run(now: now)
    let rows = file.read()?.rows
    XCTAssertEqual(rows?.count, 1)
    XCTAssertEqual(
      rows?.map(\.payee), [nil]
    )
  }

  /// A failed refresh keeps the rows,
  /// dated when one last worked, and says
  /// so;
  /// the next that works clears it.
  func testFailureKeepsTheLastTime()
    async throws {
    let web = try backend([
      synced(),
      TestWeb.reply("", status: 500),
      TestWeb.sync([
        SyncPages.page(cursor: "c2"),
      ]),
    ])
    let button = try refresh(web)
    await button.run(now: now)
    await button.run(now: now + 60)
    let failed = file.read()
    XCTAssertEqual(failed?.updated, now)
    XCTAssertEqual(failed?.rows.count, 1)
    XCTAssertEqual(
      failed?.problem, .failed
    )
    XCTAssertEqual(reloads, 2)
    await button.run(now: now + 120)
    let fixed = file.read()
    XCTAssertEqual(
      fixed?.updated, now + 120
    )
    XCTAssertNil(fixed?.problem)
  }

  /// A reply that says Plaid is still
  /// getting a bank's transactions is no
  /// finished refresh: after a failure
  /// the feed stays dated when one last
  /// got everything, marked as waiting,
  /// until one does again.
  func testPreparingIsNotFresh()
    async throws {
    let web = try backend([
      synced(),
      TestWeb.reply("", status: 500),
      TestWeb.sync([
        SyncPages.page(
          cursor: "c2", preparing: true
        ),
      ]),
      TestWeb.sync([
        SyncPages.page(cursor: "c3"),
      ]),
    ])
    let button = try refresh(web)
    var problems: [WidgetFeed.Problem?] = []
    var times: [Date?] = []
    for wait in [0.0, 60, 120, 180] {
      await button.run(now: now + wait)
      let feed = file.read()
      problems.append(feed?.problem)
      times.append(feed?.updated)
    }
    XCTAssertEqual(
      problems,
      [nil, .failed, .preparing, nil]
    )
    XCTAssertEqual(
      times, [now, now, now, now + 180]
    )
  }

  /// If no refresh ever worked, a failed
  /// one's feed is as old as the try.
  func testFirstFailureIsDatedNow()
    async throws {
    let web = backend([])
    try await refresh(web).run(now: now)
    let feed = file.read()
    XCTAssertEqual(feed?.updated, now)
    XCTAssertEqual(
      feed?.problem, .failed
    )
  }

  /// No token to read: nothing is sent
  /// and the feed stays as it was.
  func testNoTokenChangesNothing()
    async throws {
    let web = backend([])
    let last = WidgetFeed.sample(at: now)
    try file.write(last)
    try await refresh(web, record: nil)
      .run(now: now + 60)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertEqual(file.read(), last)
    XCTAssertEqual(reloads, 0)
  }

  /// A feed that can't be saved keeps
  /// the warning the settings showed.
  func testUnsavedFeedKeepsTheWarning()
    async throws {
    let web = try backend([synced()])
    let button = try refresh(
      web, store: FeedFile(url: nil)
    )
    defaults.set(
      true, forKey: WidgetFeed.unsavedKey
    )
    await button.run(now: now)
    XCTAssertTrue(
      defaults.bool(
        forKey: WidgetFeed.unsavedKey
      )
    )
    XCTAssertEqual(reloads, 0)
  }
}
