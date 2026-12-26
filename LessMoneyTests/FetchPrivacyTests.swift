@testable import LessMoney
import XCTest

/// The app's privacy changes and what
/// the widget fetched itself: rows the
/// new feed wouldn't let show are
/// dropped at once, and count as shown
/// when a change can't be saved.
@MainActor
final class FetchPrivacyTests: XCTestCase {
  private struct Broken: Error {}

  /// The app's feed, whose writes and
  /// removals can be made to fail.
  private final class FakeStore: FeedStore {
    var feed: WidgetFeed?
    var clears = true

    func read() -> WidgetFeed? { feed }

    func write(_: WidgetFeed) throws {
      throw Broken()
    }

    func clear() throws {
      guard clears else { throw Broken() }
      feed = nil
    }
  }

  private let rig = FetchRig()
  private var now: Date { rig.now }
  private var reloads = 0
  /// A folder of this test's own, which
  /// can be locked.
  private let folder = URL
    .temporaryDirectory
    .appending(path: UUID().uuidString)

  /// The widget's own rows, with details,
  /// newer than the app's feed.
  private var detailed: WidgetFeed {
    let rows = WidgetFeed.sample(at: now)
      .rows
    return WidgetFeed(
      isOn: true,
      updated: now,
      rows: rows,
      detail: .shown,
      setup: "s0"
    )
  }

  private func writer(
    _ store: any FeedStore,
    _ fetches: FetchFile
  ) -> FeedWriter {
    FeedWriter(
      store: store, fetches: fetches
    ) {
      self.reloads += 1
    }
  }

  /// Sets whether files in `folder` can
  /// be replaced.
  private func lock(_ locked: Bool) throws {
    try FileManager.default.setAttributes(
      [
        .posixPermissions:
          locked ? 0o555 : 0o755,
      ],
      ofItemAtPath: folder.path
    )
  }

  /// Off, details hidden, or another
  /// token: the widget's rows go as the
  /// app's feed is saved.
  func testChangeDropsFetchedRows() {
    let changes = [
      rig.feed(age: 0, isOn: false),
      rig.feed(age: 0, hides: true),
      rig.feed(age: 0, setup: "s1"),
      rig.feed(age: 0, setup: nil),
    ]
    for change in changes {
      rig.fetches.write(
        Fetched(feed: detailed, seen: "s")
      )
      let saved = writer(
        rig.feeds, rig.fetches
      )
      .save { change }
      XCTAssertEqual(saved, .done)
      XCTAssertEqual(
        rig.fetches.read(),
        Fetched(seen: "s")
      )
    }
    // One that still fits stays.
    let kept = Fetched(feed: detailed)
    rig.fetches.write(kept)
    _ = writer(rig.feeds, rig.fetches)
      .save { self.rig.feed(age: 60) }
    XCTAssertEqual(rig.fetches.read(), kept)
  }

  /// The app's feed has no rows, the
  /// widget shows its own with details,
  /// and hiding them, or turning the
  /// widget off, can't be saved: the
  /// widget's rows go, the old feed goes
  /// with its setting, and the widget is
  /// redrawn. A fetch after that finds
  /// no feed to fetch under.
  func testFailedChangeLeavesNoOldSetting()
    async {
    let changes = [
      rig.feed(age: 0, hides: true),
      rig.feed(age: 0, isOn: false),
    ]
    for change in changes {
      let store = FakeStore()
      store.feed = rig.feed(age: 60)
      rig.fetches.write(
        Fetched(feed: detailed)
      )
      reloads = 0
      let saved = writer(store, rig.fetches)
        .save { change }
      XCTAssertEqual(saved, .done)
      XCTAssertEqual(reloads, 1)
      XCTAssertNil(rig.fetches.read()?.feed)
      XCTAssertNil(store.feed)
    }
    // The widget's next run: the feed
    // file is gone, as the store's was.
    let web = TestWeb([])
    let next = await rig.fetch(web)
      .run(now: now + FeedFetch.gap * 3)
    XCTAssertNil(next)
    XCTAssertNil(rig.fetches.read())
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
  }

  /// With no rows in either file, a
  /// tighter setting that can't be saved
  /// still removes the old one; if that
  /// fails too, the save says so.
  func testTighterSettingNeedsNoRows() {
    let store = FakeStore()
    store.feed = rig.feed(age: 60)
    let hidden = rig.feed(
      age: 0, hides: true
    )
    XCTAssertTrue(
      hidden.tightens(store.feed)
    )
    XCTAssertFalse(
      rig.feed(age: 0).tightens(hidden)
    )
    XCTAssertFalse(hidden.tightens(nil))
    let off = rig.feed(age: 0, isOn: false)
    XCTAssertFalse(hidden.tightens(off))
    store.clears = false
    var saved = writer(store, rig.fetches)
      .save { hidden }
    XCTAssertEqual(saved, .exposed)
    store.clears = true
    saved = writer(store, rig.fetches)
      .save { hidden }
    XCTAssertEqual(saved, .done)
    XCTAssertNil(store.feed)
  }

  /// A change that isn't tighter (another
  /// token) and can't be saved keeps the
  /// app's feed, but the widget's rows
  /// are dropped and it's redrawn.
  func testFailedOtherChangeRedraws() {
    let store = FakeStore()
    store.feed = rig.feed(age: 60)
    rig.fetches.write(
      Fetched(feed: detailed)
    )
    let saved = writer(store, rig.fetches)
      .save {
        self.rig.feed(age: 0, setup: "s1")
      }
    XCTAssertEqual(saved, .kept)
    XCTAssertEqual(reloads, 1)
    XCTAssertNil(rig.fetches.read()?.feed)
    // Nothing dropped, nothing redrawn.
    let again = writer(store, rig.fetches)
      .save {
        self.rig.feed(age: 0, setup: "s1")
      }
    XCTAssertEqual(again, .kept)
    XCTAssertEqual(reloads, 1)
  }

  /// An automatic refresh whose turn
  /// can't be claimed doesn't run: the
  /// time can't be noted (a folder that
  /// can't be written), or the lock is
  /// held.
  func testNoClaimNoFetch() async throws {
    try FileManager.default
      .createDirectory(
        at: folder,
        withIntermediateDirectories: true
      )
    let fetches = FetchFile(
      url: folder.appending(path: "f.json")
    )
    try rig.app(age: FeedFetch.gap)
    let app = try XCTUnwrap(
      rig.feeds.read()
    )
    fetches.write(
      Fetched(seen: Fetched.stamp(of: app))
    )
    let path = try XCTUnwrap(
      fetches.lock?.path
    )
    let held = open(
      path, O_CREAT | O_RDWR, 0o644
    )
    defer { close(held) }
    let web = TestWeb([])
    let fetch = FeedFetch(
      feeds: rig.feeds,
      fetches: fetches,
      record: { self.rig.record },
      transport: web
    )
    // Held by another.
    XCTAssertEqual(flock(held, LOCK_EX), 0)
    XCTAssertFalse(
      fetches.claim(now, every: 60)
    )
    var next = await fetch.run(now: now)
    XCTAssertEqual(next, now + FeedFetch.gap)
    XCTAssertEqual(flock(held, LOCK_UN), 0)
    // Free, but the time can't be noted.
    try lock(true)
    defer { try? lock(false) }
    XCTAssertFalse(
      fetches.claim(now, every: 60)
    )
    next = await fetch.run(now: now)
    XCTAssertEqual(next, now + FeedFetch.gap)
    XCTAssertNil(fetches.paced)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
  }

  /// If the widget's rows can't be
  /// dropped either, the app's feed goes,
  /// which stops them showing; if that
  /// fails too, the save says the change
  /// wasn't applied.
  func testUndroppableRowsCountAsShown()
    throws {
    try FileManager.default
      .createDirectory(
        at: folder,
        withIntermediateDirectories: true
      )
    let fetches = FetchFile(
      url: folder.appending(path: "f.json")
    )
    fetches.write(Fetched(feed: detailed))
    try lock(true)
    defer { try? lock(false) }
    let store = FakeStore()
    store.feed = rig.feed(age: 60)
    store.clears = false
    let hidden = rig.feed(
      age: 0, hides: true
    )
    var saved = writer(store, fetches)
      .save { hidden }
    XCTAssertEqual(saved, .exposed)
    XCTAssertEqual(reloads, 0)
    store.clears = true
    saved = writer(store, fetches)
      .save { hidden }
    XCTAssertEqual(saved, .done)
    XCTAssertEqual(reloads, 1)
    XCTAssertNotNil(fetches.read()?.feed)
    XCTAssertNil(
      WidgetFeed.shown(
        app: store.feed,
        fetched: fetches.read()?.feed
      )
    )
  }
}
