@testable import LessMoney
import XCTest

/// The widget refreshing by itself: when
/// it fetches, what it sends and what it
/// keeps. Changes while a fetch is under
/// way are in `FetchRaceTests`.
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
    try rig.seen()
    let web = try routed(
      FetchRig.recent([
        FetchRig.line("t0"),
        FetchRig.line("t1"),
      ], cash: "-12.50")
    )
    let next = await rig.fetch(web)
      .run(now: now)
    XCTAssertEqual(next, now + gap)
    let got = try XCTUnwrap(
      rig.fetches.read()
    )
    XCTAssertEqual(rig.fetches.paced, now)
    let feed = try XCTUnwrap(got.feed)
    XCTAssertTrue(feed.isOn)
    XCTAssertEqual(feed.updated, now)
    XCTAssertNil(feed.problem)
    XCTAssertEqual(feed.setup, "s0")
    XCTAssertEqual(
      feed.cash?.map(\.value), [-12.5]
    )
    XCTAssertNil(feed.month)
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
    try rig.seen()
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
    try rig.seen()
    let web = try routed(
      FetchRig.recent(
        [FetchRig.line("t0")], cash: "5"
      )
    )
    _ = await rig.fetch(web).run(now: now)
    let feed = try XCTUnwrap(
      rig.fetches.read()?.feed
    )
    XCTAssertNil(feed.cash)
    XCTAssertEqual(feed.rows.count, 1)
    XCTAssertNil(feed.rows[0].payee)
    XCTAssertNil(feed.rows[0].amountText)
    XCTAssertTrue(feed.hides)
  }

  /// Off, never written, or with no token
  /// saved: nothing is sent and what was
  /// fetched goes.
  func testOffFetchesNothing()
    async throws {
    let web = TestWeb([])
    let feeds = [
      nil,
      rig.feed(age: gap, isOn: false),
      rig.feed(age: gap, setup: nil),
    ]
    for feed in feeds {
      if let feed {
        try rig.feeds.write(feed)
      }
      rig.fetches.write(Fetched(seen: "s"))
      rig.paced(60)
      let next = await rig.fetch(web)
        .run(now: now)
      XCTAssertNil(next)
      XCTAssertNil(rig.fetches.read())
      // When one last ran outlasts it,
      // so off and on again doesn't
      // fetch any sooner.
      XCTAssertEqual(
        rig.fetches.paced, now - 60
      )
    }
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
  }

  /// Not within two hours of the app's
  /// last refresh, or of its own try.
  func testWaitsBetweenFetches()
    async throws {
    let web = TestWeb([])
    try rig.app(age: 60)
    try rig.seen()
    var next = await rig.fetch(web)
      .run(now: now)
    XCTAssertEqual(next, now - 60 + gap)
    try rig.app(age: gap * 2)
    try rig.seen()
    rig.paced(120)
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
    try rig.seen()
    for record in [nil, "cut short"] {
      rig.record = record
      let next = await rig.fetch(web)
        .run(now: now)
      XCTAssertEqual(next, now + gap)
    }
    // Nothing went out, so nothing is
    // noted.
    XCTAssertNil(rig.fetches.paced)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
  }

  /// A failed call, or a bank that didn't
  /// answer, keeps what was fetched last
  /// and still waits before the next try.
  func testFailureKeepsTheLast()
    async throws {
    try rig.app(age: gap * 3)
    let old = rig.feed(age: gap)
    let replies = try [
      TestWeb.reply("no", status: 500),
      TestWeb.reply("{}"),
      FetchRig.recent(
        [FetchRig.line("t0")],
        errors: [nil, "reconnect"]
      ),
    ]
    for reply in replies {
      try rig.seen(feed: old)
      rig.paced(gap)
      let web = try routed(reply)
      let next = await rig.fetch(web)
        .run(now: now)
      XCTAssertEqual(next, now + gap)
      let kept = rig.fetches.read()
      XCTAssertEqual(rig.fetches.paced, now)
      XCTAssertEqual(kept?.feed, old)
      let asks = await web.requests(
        to: "refresh"
      )
      XCTAssertEqual(asks.count, 1)
    }
  }

  /// The first reload, and one after the
  /// app changes whether details show or
  /// which token is saved, sends nothing
  /// and drops what was fetched before;
  /// the fetch comes when it's next due.
  func testAChangeDrawsAtOnce()
    async throws {
    try rig.app(age: gap * 3, hides: true)
    let quiet = TestWeb([])
    let lasts = [
      nil,
      Fetched(
        feed: rig.feed(age: gap),
        seen: "s0 false"
      ),
      Fetched(seen: "s9 true"),
    ]
    rig.paced(60)
    for last in lasts {
      rig.fetches.clear()
      if let last {
        rig.fetches.write(last)
      }
      let next = await rig.fetch(quiet)
        .run(now: now)
      XCTAssertEqual(
        next, now + FeedFetch.soon
      )
      let kept = rig.fetches.read()
      XCTAssertNil(kept?.feed)
      XCTAssertEqual(kept?.seen, "s0 true")
      XCTAssertEqual(
        rig.fetches.paced, now - 60
      )
    }
    let sent = await quiet.sent
    XCTAssertTrue(sent.isEmpty)
    // Two hours after the last one ran.
    let web = try routed(
      FetchRig.recent([FetchRig.line("t0")])
    )
    _ = await rig.fetch(web)
      .run(now: now - 60 + gap)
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
