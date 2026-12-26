@testable import LessMoney
import XCTest

/// What the widget fetched itself: its
/// file, when the widget shows it rather
/// than the app's feed, and how the
/// backend's answer reads.
@MainActor
final class FetchedTests: XCTestCase {
  private let rig = FetchRig()
  private var now: Date { rig.now }

  private func feed(
    age: TimeInterval,
    isOn: Bool = true,
    detail: WidgetFeed.Detail? = .shown,
    setup: String? = "s0"
  ) -> WidgetFeed {
    WidgetFeed(
      isOn: isOn,
      updated: now - age,
      rows: [],
      detail: detail,
      setup: setup
    )
  }

  func testFileKeepsWhatWasFetched() {
    let file = rig.fetches
    XCTAssertNil(file.read())
    let kept = Fetched(
      feed: feed(age: 0), seen: "s0 false"
    )
    file.write(kept)
    XCTAssertEqual(file.read(), kept)
    // Its rows can go alone.
    file.dropFeed()
    XCTAssertEqual(
      file.read(), Fetched(seen: "s0 false")
    )
    file.clear()
    XCTAssertNil(file.read())
    file.dropFeed()
    XCTAssertNil(file.read())
    // Without the App Group there's no
    // file: nothing is kept.
    let none = FetchFile(url: nil)
    none.write(kept)
    none.clear()
    XCTAssertNil(none.read())
    XCTAssertNil(none.paced)
    XCTAssertTrue(
      none.claim(now, every: 60)
    )
    XCTAssertTrue(
      none.claim(now, every: 60)
    )
  }

  /// An automatic refresh claims its
  /// turn: one in each gap, and the time
  /// stays when the rest is cleared.
  func testOneClaimInEachGap() {
    let file = rig.fetches
    XCTAssertNil(file.paced)
    XCTAssertTrue(file.claim(now, every: 60))
    XCTAssertEqual(file.paced, now)
    XCTAssertFalse(
      file.claim(now + 59, every: 60)
    )
    XCTAssertEqual(file.paced, now)
    file.clear()
    XCTAssertFalse(
      file.claim(now + 59, every: 60)
    )
    XCTAssertTrue(
      file.claim(now + 60, every: 60)
    )
    XCTAssertEqual(file.paced, now + 60)
    // With no folder for the lock,
    // there's no claim.
    let lost = FetchFile(
      url: .temporaryDirectory.appending(
        path: "\(UUID())/f.json"
      )
    )
    XCTAssertFalse(
      lost.claim(now, every: 60)
    )
  }

  /// The widget and the app claim from
  /// two processes: of many at once, one
  /// gets it.
  func testCompetingClaimsGiveOne()
    async {
    let file = rig.fetches
    let time = now
    let won = await withTaskGroup(
      of: Bool.self
    ) { group in
      for _ in 0..<24 {
        group.addTask {
          file.claim(time, every: 60)
        }
      }
      var count = 0
      for await claimed in group
      where claimed {
        count += 1
      }
      return count
    }
    XCTAssertEqual(won, 1)
  }

  /// The newer of the two shows, only
  /// with the widget on in the app's feed
  /// and details as the app's feed has
  /// them.
  func testShowsTheNewer() {
    let app = feed(age: 60)
    let newer = feed(age: 0)
    let shown = WidgetFeed.shown
    XCTAssertEqual(
      shown(app, newer), newer
    )
    XCTAssertEqual(
      shown(app, feed(age: 120)), app
    )
    XCTAssertEqual(shown(app, nil), app)
    XCTAssertNil(shown(nil, newer))
    let off = feed(age: 60, isOn: false)
    XCTAssertEqual(shown(off, newer), off)
    let hidden = feed(
      age: 60, detail: .hidden
    )
    XCTAssertEqual(
      shown(hidden, newer), hidden
    )
    XCTAssertEqual(
      shown(
        app, feed(age: 0, detail: .hidden)
      ),
      app
    )
    // Nor what was fetched for another
    // saved token, or with none.
    XCTAssertEqual(
      shown(app, feed(age: 0, setup: "s1")),
      app
    )
    let bare = feed(age: 60, setup: nil)
    XCTAssertEqual(
      shown(bare, feed(age: 0, setup: nil)),
      bare
    )
  }

  /// A feed saved before 0.7.5 doesn't say
  /// whether it hides details: it does,
  /// unless a row shows one.
  func testOlderFeedsHideUnlessShown() {
    XCTAssertTrue(
      feed(age: 0, detail: nil).hides
    )
    XCTAssertFalse(
      WidgetFeed.sample(at: now).hides
    )
    XCTAssertFalse(feed(age: 0).hides)
  }

  private func reply(
    _ answer: TestWeb.Reply
  ) throws -> RecentReply {
    try JSONDecoder().decode(
      RecentReply.self,
      from: answer.get().0
    )
  }

  func testAnswerReadsAsRows() throws {
    let read = try reply(
      FetchRig.recent([
        FetchRig.line("t0"),
        FetchRig.line("t1", date: "soon"),
        FetchRig.line("t2", currency: nil),
        FetchRig.line(
          "t3", date: "2026-01-29"
        ),
      ])
    )
    XCTAssertTrue(read.isWhole)
    let rows = read.rows(
      hides: false, calendar: FetchRig.utc
    )
    XCTAssertEqual(
      rows.map(\.payee),
      ["Shop t0", "Shop t3"]
    )
    XCTAssertEqual(
      rows.map(\.id), ["0", "3"]
    )
    XCTAssertEqual(rows[0].amount, -4.5)
    XCTAssertEqual(rows[0].currency, "USD")
    XCTAssertTrue(rows[0].isPending)
    // Noon that day.
    let noon = Date(
      timeIntervalSince1970: 1_769_774_400
    )
    XCTAssertEqual(rows[0].date, noon)
    let hidden = read.rows(
      hides: true, calendar: FetchRig.utc
    )
    XCTAssertEqual(hidden.count, 2)
    XCTAssertNil(hidden[0].payee)
    XCTAssertNil(hidden[0].amountText)
  }

  func testKeepsOnlyWhatTheWidgetShows()
    throws {
    let many = (0..<20).map {
      FetchRig.line("t\($0)")
    }
    let read = try reply(
      FetchRig.recent(
        many, errors: [nil, "preparing"]
      )
    )
    XCTAssertFalse(read.isWhole)
    XCTAssertEqual(
      read.rows(
        hides: false,
        calendar: FetchRig.utc
      )
      .count,
      WidgetFeed.limit
    )
  }
}
