@testable import LessMoney
import XCTest

/// The widget refreshing by itself: when
/// it fetches, what it sends and what it
/// keeps.
@MainActor
final class FeedFetchTests: XCTestCase {
  private let rig = FetchRig()
  private var now: Date { rig.now }
  private let gap = FeedFetch.gap

  private func routed(
    _ recent: TestWeb.Reply
  ) throws -> RoutedWeb {
    try RoutedWeb(
      TestWeb.reply("{\"items\":[]}"),
      [recent]
    )
  }

  func testFetchesAndAsksTheBanks()
    async throws {
    try rig.app(age: gap)
    let web = try routed(
      FetchRig.recent([
        FetchRig.line("t0"),
        FetchRig.line("t1"),
      ])
    )
    let next = await rig.fetch(web)
      .run(now: now)
    XCTAssertEqual(next, now + gap)
    let got = try XCTUnwrap(
      rig.fetches.read()
    )
    XCTAssertEqual(got.tried, now)
    let feed = try XCTUnwrap(got.feed)
    XCTAssertTrue(feed.isOn)
    XCTAssertEqual(feed.updated, now)
    XCTAssertNil(feed.problem)
    XCTAssertEqual(
      feed.rows.map(\.payee),
      ["Shop t0", "Shop t1"]
    )
    XCTAssertEqual(
      feed.rows.map(\.isPending),
      [true, false]
    )
    // The widget now shows it, not the
    // app's older feed, which stays.
    XCTAssertEqual(
      WidgetFeed.shown(
        app: rig.feeds.read(),
        fetched: feed
      ),
      feed
    )
    XCTAssertEqual(
      rig.feeds.read()?.updated, now - gap
    )
  }

  /// The rows first, then the ask, each
  /// with the token in its header and the
  /// widget's shorter time.
  func testSendsTwoCalls() async throws {
    try rig.app(age: gap)
    let web = try routed(FetchRig.recent([]))
    _ = await rig.fetch(web).run(now: now)
    let sent = await web.sent
    XCTAssertEqual(
      sent.map(\.url?.absoluteString),
      [
        "https://api.example/api/recent",
        "https://api.example/api/refresh",
      ]
    )
    for request in sent {
      XCTAssertEqual(
        request.value(
          forHTTPHeaderField:
            "Authorization"
        ),
        "Bearer test-token"
      )
      XCTAssertEqual(
        request.timeoutInterval,
        FeedFetch.timeout
      )
    }
  }

  /// With details hidden in the app, what
  /// it keeps has no payees or amounts.
  func testHiddenDetailsStayOut()
    async throws {
    try rig.app(age: gap, hides: true)
    let web = try routed(
      FetchRig.recent([FetchRig.line("t0")])
    )
    _ = await rig.fetch(web).run(now: now)
    let feed = try XCTUnwrap(
      rig.fetches.read()?.feed
    )
    XCTAssertEqual(feed.rows.count, 1)
    XCTAssertNil(feed.rows[0].payee)
    XCTAssertNil(feed.rows[0].amountText)
    XCTAssertTrue(feed.hides)
  }

  /// Off, or never written: nothing is
  /// sent and what was fetched goes.
  func testOffFetchesNothing()
    async throws {
    let web = TestWeb([])
    rig.fetches.write(Fetched(tried: now))
    var next = await rig.fetch(web)
      .run(now: now)
    XCTAssertNil(next)
    XCTAssertNil(rig.fetches.read())
    try rig.app(age: gap, isOn: false)
    rig.fetches.write(Fetched(tried: now))
    next = await rig.fetch(web)
      .run(now: now)
    XCTAssertNil(next)
    XCTAssertNil(rig.fetches.read())
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
  }

  /// Not within two hours of the app's
  /// last refresh, or of its own try.
  func testWaitsBetweenFetches()
    async throws {
    let web = TestWeb([])
    try rig.app(age: 60)
    var next = await rig.fetch(web)
      .run(now: now)
    XCTAssertEqual(next, now - 60 + gap)
    try rig.app(age: gap * 2)
    rig.fetches.write(
      Fetched(tried: now - 120)
    )
    next = await rig.fetch(web)
      .run(now: now)
    XCTAssertEqual(next, now - 120 + gap)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
  }

  /// No token to read (none saved, or the
  /// iPhone locked since it started): it
  /// tries again later.
  func testNeedsTheToken() async throws {
    let web = TestWeb([])
    try rig.app(age: gap)
    var none = rig
    for record in [nil, "cut short"] {
      none.record = record
      let next = await none.fetch(web)
        .run(now: now)
      XCTAssertEqual(next, now + gap)
    }
    XCTAssertNil(rig.fetches.read())
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
  }

  /// A failed call, or a bank that didn't
  /// answer, keeps what was fetched last
  /// and still waits before the next try.
  func testFailureKeepsTheLast()
    async throws {
    try rig.app(age: gap * 3)
    let old = WidgetFeed(
      isOn: true,
      updated: now - gap,
      rows: [],
      detail: .shown
    )
    let replies = try [
      TestWeb.reply("no", status: 500),
      TestWeb.reply("{}"),
      FetchRig.recent(
        [FetchRig.line("t0")],
        errors: [nil, "reconnect"]
      ),
    ]
    for reply in replies {
      rig.fetches.write(
        Fetched(tried: now - gap, feed: old)
      )
      let web = try routed(reply)
      let next = await rig.fetch(web)
        .run(now: now)
      XCTAssertEqual(next, now + gap)
      XCTAssertEqual(
        rig.fetches.read(),
        Fetched(tried: now, feed: old)
      )
      let asks = await web.requests(
        to: "refresh"
      )
      XCTAssertEqual(asks.count, 1)
    }
  }

  /// After the app changes whether details
  /// show, the reload it asked for sends
  /// nothing, drops what was fetched the
  /// other way and fetches soon after.
  func testSettingChangeDrawsAtOnce()
    async throws {
    try rig.app(age: gap * 3, hides: true)
    let shown = WidgetFeed(
      isOn: true,
      updated: now - gap,
      rows: [],
      detail: .shown
    )
    rig.fetches.write(
      Fetched(tried: now - 60, feed: shown)
    )
    let quiet = TestWeb([])
    var next = await rig.fetch(quiet)
      .run(now: now)
    XCTAssertEqual(
      next, now + FeedFetch.soon
    )
    XCTAssertNil(rig.fetches.read()?.feed)
    let sent = await quiet.sent
    XCTAssertTrue(sent.isEmpty)
    let web = try routed(
      FetchRig.recent([FetchRig.line("t0")])
    )
    next = await rig.fetch(web)
      .run(now: now + FeedFetch.soon)
    XCTAssertEqual(
      rig.fetches.read()?.feed?.rows.count,
      1
    )
  }

  /// What the widget runs: the shared
  /// files, the Keychain and the network.
  func testLive() {
    let live = FeedFetch.live
    XCTAssertEqual(
      live.feeds.url, FeedFile.shared.url
    )
    XCTAssertEqual(
      live.fetches.url, FetchFile.shared.url
    )
    _ = live.record()
    XCTAssertTrue(
      live.transport is URLSession
    )
    XCTAssertEqual(
      WidgetFeed.current?.isOn,
      FeedFile.shared.read()?.isOn
    )
  }
}
