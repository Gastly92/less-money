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
        Fetched(
          tried: now, feed: detailed
        )
      )
      let saved = writer(
        rig.feeds, rig.fetches
      )
      .save { change }
      XCTAssertEqual(saved, .done)
      XCTAssertEqual(
        rig.fetches.read(),
        Fetched(tried: now)
      )
    }
    // One that still fits stays.
    let kept = Fetched(
      tried: now, feed: detailed
    )
    rig.fetches.write(kept)
    _ = writer(rig.feeds, rig.fetches)
      .save { self.rig.feed(age: 60) }
    XCTAssertEqual(rig.fetches.read(), kept)
  }

  /// The app's feed has no rows, the
  /// widget shows its own with details,
  /// and hiding them can't be saved: the
  /// widget's rows still go, so nothing
  /// hidden shows.
  func testFailedChangeDropsFetchedRows() {
    let store = FakeStore()
    store.feed = rig.feed(age: 60)
    rig.fetches.write(
      Fetched(tried: now, feed: detailed)
    )
    let saved = writer(store, rig.fetches)
      .save {
        self.rig.feed(age: 0, hides: true)
      }
    XCTAssertEqual(saved, .kept)
    XCTAssertNil(rig.fetches.read()?.feed)
    XCTAssertEqual(
      WidgetFeed.shown(
        app: store.feed,
        fetched: rig.fetches.read()?.feed
      ),
      store.feed
    )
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
    fetches.write(
      Fetched(tried: now, feed: detailed)
    )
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
