@testable import LessMoney
import XCTest

/// Saving the widget's feed: a failure
/// keeps the last one, unless the new one
/// is more private.
@MainActor
final class FeedWriterTests: XCTestCase {
  private struct Broken: Error {}

  /// A store whose writes, and removals,
  /// can be made to fail.
  private final class FakeStore: FeedStore {
    var feed: WidgetFeed?
    var writes = true
    var clears = true

    func read() -> WidgetFeed? { feed }

    func write(_ new: WidgetFeed) throws {
      guard writes else { throw Broken() }
      feed = new
    }

    func clear() throws {
      guard clears else { throw Broken() }
      feed = nil
    }
  }

  private let now = TestScreens.now
  private var reloads = 0
  /// A new file for each test.
  private let file = FeedFile(
    url: .temporaryDirectory
      .appending(path: UUID().uuidString)
  )

  private func writer(
    _ store: any FeedStore
  ) -> FeedWriter {
    FeedWriter(store: store) {
      self.reloads += 1
    }
  }

  /// The sample feed: off (no rows), or
  /// without payees and amounts.
  private func feed(
    isOn: Bool = true,
    hides: Bool = false
  ) -> WidgetFeed {
    let rows = WidgetFeed.sample(at: now)
      .rows.map {
        WidgetFeed.Row(
          id: $0.id,
          payee: hides ? nil : $0.payee,
          amountText: hides
            ? nil : $0.amountText,
          currency: $0.currency,
          date: $0.date,
          isPending: $0.isPending
        )
      }
    return WidgetFeed(
      isOn: isOn,
      updated: now,
      rows: isOn ? rows : []
    )
  }

  func testSavesAndRedraws() {
    XCTAssertNil(file.read())
    let shown = feed()
    XCTAssertEqual(
      writer(file).save { shown }, .done
    )
    XCTAssertEqual(file.read(), shown)
    XCTAssertEqual(reloads, 1)
    try? file.clear()
    XCTAssertNil(file.read())
  }

  func testFailureKeepsTheLastFeed() {
    let saver = writer(file)
    let good = feed()
    XCTAssertEqual(
      saver.save { good }, .done
    )
    let failed = saver.save {
      throw Broken()
    }
    XCTAssertEqual(failed, .kept)
    XCTAssertEqual(file.read(), good)
    XCTAssertEqual(reloads, 1)
    // Later, the widget marks it out of
    // date rather than dropping it.
    let later = now
      + WidgetFeed.staleAfter + 1
    XCTAssertEqual(
      WidgetFeed.look(
        of: file.read(), now: later
      ),
      .rows(stale: true)
    )
  }

  /// A routine update that can't be
  /// written keeps the last feed.
  func testFailedUpdateKeepsTheLastFeed() {
    let store = FakeStore()
    store.feed = feed()
    store.writes = false
    let saved = writer(store).save {
      feed()
    }
    XCTAssertEqual(saved, .kept)
    XCTAssertEqual(store.feed, feed())
    XCTAssertEqual(reloads, 0)
  }

  /// Turning the widget off, or hiding
  /// details, when the new feed can't be
  /// written removes the shown one.
  func testFailedPrivateChangeClears() {
    for new in [
      feed(isOn: false), feed(hides: true),
    ] {
      let store = FakeStore()
      store.feed = feed()
      store.writes = false
      let saved = writer(store).save {
        new
      }
      XCTAssertEqual(saved, .done)
      XCTAssertNil(store.feed)
    }
    XCTAssertEqual(reloads, 2)
  }

  /// If the shown feed can't be removed
  /// either, the save says the change
  /// wasn't applied.
  func testUnremovableFeedIsReported() {
    let store = FakeStore()
    store.feed = feed()
    store.writes = false
    store.clears = false
    let saved = writer(store).save {
      feed(hides: true)
    }
    XCTAssertEqual(saved, .exposed)
    XCTAssertEqual(store.feed, feed())
    XCTAssertEqual(reloads, 0)
  }

  func testWarningFollowsTheLastSave() {
    let done = FeedWriter.Saved.done
    let kept = FeedWriter.Saved.kept
    let exposed = FeedWriter.Saved.exposed
    XCTAssertFalse(done.warns(true))
    XCTAssertTrue(kept.warns(true))
    XCTAssertFalse(kept.warns(false))
    XCTAssertTrue(exposed.warns(false))
  }

  func testWhatCountsAsMorePrivate() {
    let shown = feed()
    let hidden = feed(hides: true)
    let off = feed(isOn: false)
    XCTAssertTrue(off.hidesMore(than: shown))
    XCTAssertTrue(
      off.hidesMore(than: hidden)
    )
    XCTAssertTrue(
      hidden.hidesMore(than: shown)
    )
    XCTAssertFalse(
      shown.hidesMore(than: hidden)
    )
    XCTAssertFalse(
      hidden.hidesMore(than: hidden)
    )
    XCTAssertFalse(off.hidesMore(than: off))
    XCTAssertFalse(off.hidesMore(than: nil))
  }

  func testNoContainerSavesNothing() {
    let none = FeedFile(url: nil)
    XCTAssertNil(none.read())
    XCTAssertThrowsError(
      try none.write(feed())
    )
    XCTAssertThrowsError(try none.clear())
    XCTAssertEqual(
      writer(none).save { feed() }, .kept
    )
    XCTAssertEqual(reloads, 0)
  }

  func testUnreadableFeedReadsAsNone()
    throws {
    let url = try XCTUnwrap(file.url)
    try Data("nope".utf8).write(to: url)
    XCTAssertNil(file.read())
  }

  func testPhoneWriterUsesTheAppGroup() {
    // Nil in an unsigned test build.
    _ = FeedFile.shared.url
    let phone = FeedWriter(
      store: FeedFile.shared
    )
    phone.reload()
  }
}
