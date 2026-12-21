@testable import LessMoney
import SwiftData
import XCTest

/// Leaving the app during the refreshes
/// that follow asking the banks, and
/// coming back before they'd have ended.
@MainActor
final class AskResumeTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "askResume.\(UUID())"
  ) ?? .standard
  private let pauses = Pauses()

  private var syncedAt: Double {
    defaults.double(
      forKey: SyncResult.timeKey
    )
  }

  private var askedAt: Double {
    defaults.double(
      forKey: SyncResult.askedKey
    )
  }

  private func make(
    _ web: any Transport
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(
        "https://x.example\nt0"
      ),
      defaults: defaults,
      transport: web,
      waits: [5, 10, 15]
    ) { [pauses] in
      await pauses.pause($0)
    }
  }

  /// A refresh that's cancelled during
  /// its first wait, as on leaving the
  /// app.
  private func leave(
    _ refresher: Refresher,
    in context: ModelContext
  ) async {
    pauses.during = { [pauses] in
      for tap in pauses.taps {
        tap.cancel()
      }
    }
    let day = now
    let tap = Task {
      await refresher.refreshNow(
        in: context, now: day
      )
    }
    pauses.taps.append(tap)
    await tap.value
    pauses.during = nil
  }

  /// Left during a wait: no refresh after
  /// it, and no later time on record.
  func testLeavingMidWaitStops()
    async throws {
    let web = try RoutedWeb(
      AskWeb.asked(true),
      [AskWeb.synced(), AskWeb.synced()]
    )
    try await leave(
      make(web), in: context()
    )
    let syncs = await web
      .requests(to: "sync")
    XCTAssertEqual(syncs.count, 1)
    XCTAssertEqual(pauses.waits, [5])
    let time = now
      .timeIntervalSinceReferenceDate
    XCTAssertEqual(syncedAt, time)
    XCTAssertEqual(askedAt, time)
    XCTAssertNil(
      defaults.string(forKey: AskPhase.key)
    )
  }

  /// Back 8 seconds after a bank was
  /// asked: the backend doesn't ask it
  /// again, but the refreshes still due
  /// run, and bring what Plaid fetched
  /// meanwhile.
  func testComingBackResumes()
    async throws {
    let late = try TestWeb.sync([
      SyncPages.page(
        accounts: [SyncPages.account("a0")],
        added: [SyncPages.entry("e1")]
      ),
    ])
    let web = try RoutedWeb(
      asks: [
        AskWeb.asked(true),
        AskWeb.asked(false),
      ],
      syncs: [
        AskWeb.synced(), AskWeb.synced(),
        AskWeb.synced(), late,
      ]
    )
    let refresher = make(web)
    let context = try context()
    await leave(refresher, in: context)
    let back = now.addingTimeInterval(8)
    pauses.during = { [pauses, defaults] in
      pauses.seen.append(
        defaults.string(
          forKey: AskPhase.key
        )
      )
    }
    await refresher.refreshNow(
      in: context, now: back
    )
    XCTAssertEqual(
      pauses.waits, [5, 7, 15]
    )
    XCTAssertEqual(
      pauses.seen, ["asked", "asked"]
    )
    let asks = await web
      .requests(to: "refresh")
    XCTAssertEqual(asks.count, 2)
    let syncs = await web
      .requests(to: "sync")
    XCTAssertEqual(syncs.count, 4)
    XCTAssertEqual(
      try entries(context).count, 1
    )
    let time = now
      .timeIntervalSinceReferenceDate
    XCTAssertEqual(syncedAt, time + 30)
    XCTAssertEqual(askedAt, time)
  }

  /// Back after the last refresh would
  /// have run, the bank still not asked
  /// again: one refresh.
  func testComingBackLateRefreshesOnce()
    async throws {
    let web = try RoutedWeb(
      asks: [
        AskWeb.asked(true),
        AskWeb.asked(false),
      ],
      syncs: [
        AskWeb.synced(), AskWeb.synced(),
      ]
    )
    let refresher = make(web)
    let context = try context()
    await leave(refresher, in: context)
    await refresher.refreshNow(
      in: context,
      now: now.addingTimeInterval(30)
    )
    XCTAssertEqual(pauses.waits, [5])
    let syncs = await web
      .requests(to: "sync")
    XCTAssertEqual(syncs.count, 2)
  }

  /// A new token, or none, has no bank
  /// asked on record.
  func testTokenChangeForgetsAsking()
    async throws {
    let refresher = make(TestWeb([]))
    let key = SyncResult.askedKey
    defaults.set(1.0, forKey: key)
    XCTAssertTrue(
      refresher.save(
        token: "t1",
        address: "https://y.example"
      )
    )
    XCTAssertNil(
      defaults.object(forKey: key)
    )
    defaults.set(1.0, forKey: key)
    refresher.removeToken()
    XCTAssertNil(
      defaults.object(forKey: key)
    )
  }

  /// The waits left of 5, 10 and 15 (so
  /// 5, 15 and 30 seconds after asking).
  func testWaitsStillDue() {
    let cases: [(Double, [Double])] = [
      (0, [5, 10, 15]),
      (2, [3, 10, 15]),
      (5, [10, 15]),
      (8, [7, 15]),
      (29, [1]),
      (30, []),
      (-1, []),
    ]
    for (elapsed, due) in cases {
      XCTAssertEqual(
        SyncResult.waits(
          of: [5, 10, 15], since: elapsed
        ),
        due
      )
    }
  }
}
