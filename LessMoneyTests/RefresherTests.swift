@testable import LessMoney
import SwiftData
import XCTest

/// Refreshing: nothing until the address
/// and token are set, page after page
/// until done, and how each kind of
/// failure is recorded.
@MainActor
final class RefresherTests: XCTestCase {
  private let now = TestScreens.now
  private var store: ModelContainer?
  /// Settings of this test's own, so each
  /// starts empty.
  private let defaults = UserDefaults(
    suiteName: "refresher.\(UUID())"
  ) ?? .standard

  private func context() throws
    -> ModelContext {
    let opened = try AppStore.open(
      inMemory: true
    )
    store = opened
    return opened.mainContext
  }

  private func refresher(
    _ web: TestWeb,
    token: String? = "t0",
    address: String = "https://x.example"
  ) -> Refresher {
    defaults.set(
      address, forKey: BankStatus.addressKey
    )
    return Refresher(
      tokens: MemoryTokens(token),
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

  /// A bank that always has more stops
  /// after `rounds` replies.
  func testStopsAfterRounds() async throws {
    let context = try context()
    let page = try TestWeb.sync([
      SyncPages.page(more: true),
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
    XCTAssertEqual(result, "done")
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

  /// A token is trimmed, an empty one
  /// isn't kept, and removing it forgets
  /// the last result too.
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
      refresher.save(token: " ")
    )
    XCTAssertFalse(refresher.hasToken)
    XCTAssertTrue(
      refresher.save(token: " t0\n")
    )
    XCTAssertEqual(tokens.read(), "t0")
    XCTAssertTrue(refresher.hasToken)
    refresher.removeToken()
    XCTAssertFalse(refresher.hasToken)
    XCTAssertNil(result)
  }
}
