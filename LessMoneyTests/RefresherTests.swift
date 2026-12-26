@testable import LessMoney
import SwiftData
import XCTest

/// Refreshing: nothing until the address
/// and token are set, page after page
/// until done, how each kind of failure is
/// recorded, and how the token is kept.
@MainActor
final class RefresherTests: XCTestCase,
  SyncTesting {
  /// Settings of this test's own, so each
  /// starts empty.
  private let defaults = UserDefaults(
    suiteName: "refresher.\(UUID())"
  ) ?? .standard

  private func refresher(
    _ web: any Transport,
    token: String? = "t0",
    address: String = "https://x.example"
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(
        token.map { "\(address)\n\($0)" }
      ),
      defaults: defaults,
      transport: web
    )
  }

  private var result: String? {
    defaults.string(forKey: SyncResult.key)
  }

  /// Pages until no bank has more, each
  /// stored before the next is asked for.
  func testRefreshesPageByPage()
    async throws {
    let context = try context()
    let web = try TestWeb([
      TestWeb.sync([
        SyncPages.page(
          accounts: [
            SyncPages.account("a0"),
          ],
          cursor: "c1",
          more: true
        ),
      ]),
      TestWeb.sync([
        SyncPages.page(
          added: [SyncPages.entry("t0")],
          cursor: "c2"
        ),
      ]),
    ])
    await refresher(web).run(
      in: context, now: now
    )
    XCTAssertEqual(result, "done")
    XCTAssertEqual(
      defaults.double(
        forKey: SyncResult.timeKey
      ),
      now.timeIntervalSinceReferenceDate
    )
    let sent = await web.sent
    XCTAssertEqual(sent.count, 2)
    let second = try JSONSerialization
      .jsonObject(
        with: XCTUnwrap(sent.last?.httpBody)
      ) as? [String: [String: String]]
    XCTAssertEqual(
      second, ["cursors": ["i0": "c1"]]
    )
    XCTAssertEqual(
      try context.fetchCount(
        FetchDescriptor<Entry>()
      ),
      1
    )
  }

  /// A run of pages still going after
  /// `rounds` replies is dropped, and the
  /// refresh fails.
  func testStopsAfterRounds() async throws {
    let context = try context()
    let page = try TestWeb.sync([
      SyncPages.page(
        accounts: [SyncPages.account("a0")],
        added: [SyncPages.entry("t0")],
        more: true
      ),
    ])
    let web = TestWeb(
      Array(
        repeating: page,
        count: Refresher.rounds + 1
      )
    )
    await refresher(web).run(
      in: context, now: now
    )
    let sent = await web.sent
    XCTAssertEqual(
      sent.count, Refresher.rounds
    )
    XCTAssertEqual(result, "failed")
    XCTAssertTrue(
      try accounts(context).isEmpty
    )
    XCTAssertTrue(
      try entries(context).isEmpty
    )
  }

  /// Nothing is sent without an https
  /// address and a token.
  func testNeedsAddressAndToken()
    async throws {
    let context = try context()
    let web = TestWeb([])
    await refresher(web, token: nil).run(
      in: context, now: now
    )
    await refresher(
      web, address: "http://x.example"
    )
    .run(in: context, now: now)
    let sent = await web.sent
    XCTAssertTrue(sent.isEmpty)
    XCTAssertNil(result)
  }

  /// A refused token, a failed call and an
  /// unreachable bank are each recorded;
  /// the last good time stays.
  func testFailures() async throws {
    let context = try context()
    let cases: [(TestWeb.Reply, String)] =
      try [
        (
          TestWeb.reply("{}", status: 401),
          "refused"
        ),
        (
          .failure(URLError(.timedOut)),
          "failed"
        ),
        (
          TestWeb.sync([
            SyncPages.failed(
              "i0", "unavailable"
            ),
          ]),
          "failed"
        ),
      ]
    for (answer, expected) in cases {
      let web = TestWeb([answer])
      await refresher(web).run(
        in: context, now: now
      )
      XCTAssertEqual(result, expected)
    }
    XCTAssertEqual(
      defaults.double(
        forKey: SyncResult.timeKey
      ),
      0
    )
  }

  /// A token is kept trimmed, with the
  /// https address it's for; an empty one
  /// or a bad address keeps nothing, and
  /// removing it forgets the last result
  /// too.
  func testToken() {
    defaults.set(
      "failed", forKey: SyncResult.key
    )
    let tokens = MemoryTokens()
    let refresher = Refresher(
      tokens: tokens,
      defaults: defaults,
      transport: NoNetwork()
    )
    XCTAssertFalse(
      refresher.save(
        token: " ", address: "https://x.example"
      )
    )
    XCTAssertFalse(
      refresher.save(
        token: "t0", address: "http://x.example"
      )
    )
    XCTAssertNil(refresher.pairing)
    XCTAssertTrue(
      refresher.save(
        token: " t0\n",
        address: " https://y.example "
      )
    )
    XCTAssertEqual(
      tokens.read(), "https://y.example\nt0"
    )
    refresher.removeToken()
    XCTAssertNil(refresher.pairing)
    XCTAssertNil(result)
  }

  /// A token the Keychain won't keep
  /// leaves nothing saved.
  func testUnkeptToken() {
    let refresher = Refresher(
      tokens: Keychain(
        add: { _, _ in errSecNotAvailable },
        copy: { _, _ in errSecItemNotFound },
        remove: { _ in errSecSuccess }
      ),
      defaults: defaults,
      transport: NoNetwork()
    )
    XCTAssertFalse(
      refresher.save(
        token: "t0",
        address: "https://y.example"
      )
    )
    XCTAssertNil(refresher.pairing)
    XCTAssertNil(
      defaults.string(
        forKey: WidgetFeed.setupKey
      )
    )
  }

  /// Only the saved record counts: an
  /// address left in settings by an
  /// earlier build is never used, and a
  /// record without its address sends
  /// nothing.
  func testOnlyTheRecordCounts()
    async throws {
    let context = try context()
    defaults.set(
      "https://a.example",
      forKey: "backendAddress"
    )
    let web = try TestWeb([
      TestWeb.sync([SyncPages.page()]),
    ])
    for record in ["t1", "https://b.example\nt1"] {
      await Refresher(
        tokens: MemoryTokens(record),
        defaults: defaults,
        transport: web
      )
      .run(in: context, now: now)
    }
    let sent = await web.sent
    XCTAssertEqual(
      sent.map { $0.url?.host() },
      ["b.example"]
    )
    XCTAssertEqual(
      sent.first?.value(
        forHTTPHeaderField: "Authorization"
      ),
      "Bearer t1"
    )
  }
}
