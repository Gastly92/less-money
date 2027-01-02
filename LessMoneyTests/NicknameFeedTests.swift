@testable import LessMoney
import SwiftData
import XCTest

/// Nicknames in the widget's feed: the
/// app's rows, and the ones the widget
/// fetches itself.
@MainActor
final class NicknameFeedTests: XCTestCase,
  SyncTesting {
  private typealias Pages = SyncPages

  private let rig = FetchRig()

  /// Two accounts with a transaction
  /// each, "a0" nicknamed.
  private func stored(
    _ context: ModelContext
  ) throws {
    try apply(
      [
        Pages.page(
          accounts: [
            Pages.account("a0"),
            Pages.account("a1"),
          ],
          added: [
            Pages.entry("t0"),
            Pages.entry("t1", account: "a1"),
          ]
        ),
      ],
      in: context
    )
    try accounts(context).first?
      .nickname = "Bills"
  }

  private func feed(
    _ context: ModelContext,
    hides: Bool
  ) throws -> WidgetFeed {
    try WidgetFeed.make(
      from: entries(context),
      isOn: true,
      hidesDetails: hides,
      now: now,
      accounts: accounts(context)
    )
  }

  /// Only nicknames reach the feed, never
  /// a bank's name; none with details
  /// hidden.
  func testFeedHasOnlyNicknames() throws {
    let context = try context()
    try stored(context)
    let shown = try feed(
      context, hides: false
    )
    XCTAssertEqual(
      shown.names, ["a0": "Bills"]
    )
    XCTAssertEqual(
      shown.rows.map(\.account),
      ["Bills", nil]
    )
    let hidden = try feed(
      context, hides: true
    )
    XCTAssertNil(hidden.names)
    XCTAssertEqual(
      hidden.rows.map(\.account),
      [nil, nil]
    )
  }

  /// A feed saved before nicknames reads,
  /// with none.
  func testOlderRowsStillRead() throws {
    let old = """
      {"isOn":true,"updated":0,"rows":[\
      {"id":"0","currency":"USD",\
      "date":0,"isPending":false}]}
      """
    let read = try JSONDecoder().decode(
      WidgetFeed.self,
      from: Data(old.utf8)
    )
    XCTAssertNil(read.names)
    XCTAssertEqual(
      read.rows.map(\.account), [nil]
    )
  }

  /// What the widget fetched shows only
  /// under the nicknames it was fetched
  /// with; none is the same as not saying.
  func testFitsOnlyTheSameNicknames() {
    let app = rig.feed(
      age: 0, names: ["a0": "Bills"]
    )
    XCTAssertTrue(app.fits(app))
    XCTAssertFalse(
      rig.feed(age: 0).fits(app)
    )
    XCTAssertFalse(
      rig.feed(
        age: 0, names: ["a0": "Fun"]
      )
      .fits(app)
    )
    XCTAssertTrue(
      rig.feed(age: 0, names: [:])
        .fits(rig.feed(age: 0))
    )
  }

  /// The widget's own rows take the
  /// nicknames the app's feed has, by
  /// account, and keep them to compare.
  func testFetchedRowsAreNicknamed()
    async throws {
    try rig.feeds.write(
      rig.feed(
        age: FeedFetch.gap,
        names: ["a0": "Bills"]
      )
    )
    try rig.seen()
    let web = try RoutedWeb(
      TestWeb.reply("{\"items\":[]}"),
      [
        FetchRig.recent([
          FetchRig.line("t0", account: "a0"),
          FetchRig.line("t1", account: "a1"),
          FetchRig.line("t2"),
        ]),
      ]
    )
    _ = await rig.fetch(web)
      .run(now: rig.now)
    let feed = try XCTUnwrap(
      rig.fetches.read()?.feed
    )
    XCTAssertEqual(
      feed.rows.map(\.account),
      ["Bills", nil, nil]
    )
    XCTAssertEqual(
      feed.names, ["a0": "Bills"]
    )
    XCTAssertEqual(
      WidgetFeed.shown(
        app: rig.feeds.read(),
        fetched: feed
      ),
      feed
    )
  }

  /// With details hidden no nickname
  /// shows, whatever an older feed kept.
  func testHiddenRowsHaveNoNickname()
    async throws {
    try rig.feeds.write(
      rig.feed(
        age: FeedFetch.gap,
        hides: true,
        names: ["a0": "Bills"]
      )
    )
    try rig.seen()
    let web = try RoutedWeb(
      TestWeb.reply("{\"items\":[]}"),
      [
        FetchRig.recent([
          FetchRig.line("t0", account: "a0"),
        ]),
      ]
    )
    _ = await rig.fetch(web)
      .run(now: rig.now)
    let feed = try XCTUnwrap(
      rig.fetches.read()?.feed
    )
    XCTAssertEqual(
      feed.rows.map(\.account), [nil]
    )
    XCTAssertNil(feed.names)
  }
}
