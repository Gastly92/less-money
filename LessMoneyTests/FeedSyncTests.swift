@testable import LessMoney
import SwiftData
import SwiftUI
import XCTest

/// The feed the open app saves: dated
/// when a refresh last got every bank up
/// to date, however often it's saved, and
/// marked after one that failed.
@MainActor
final class FeedSyncTests: XCTestCase {
  private let now = TestScreens.now
  private let defaults = UserDefaults(
    suiteName: "feedSync.\(UUID())"
  ) ?? .standard
  private let file = FeedFile(
    url: .temporaryDirectory
      .appending(path: UUID().uuidString)
  )
  private var window: UIWindow?
  /// Fulfilled by the next save.
  private var waiter: XCTestExpectation?

  /// The feed saved once `act` is done.
  private func feed(
    after act: () throws -> Void
  ) async rethrows -> WidgetFeed? {
    let done = expectation(
      description: "feed saved"
    )
    done.assertForOverFulfill = false
    waiter = done
    try act()
    await fulfillment(
      of: [done], timeout: 10
    )
    return file.read()
  }

  /// Shows `FeedSync` over a store with
  /// transactions, the widget turned on.
  private func show() throws {
    defaults.set(
      true, forKey: WidgetFeed.onKey
    )
    let store = try AppStore.open(
      inMemory: true
    )
    SeedData.insert(
      into: store.mainContext, now: now
    )
    let sync = FeedSync(
      writer: FeedWriter(store: file) {
        self.waiter?.fulfill()
      },
      defaults: defaults
    )
    .modelContainer(store)
    .environment(\.now, now)
    let scenes = UIApplication.shared
      .connectedScenes
      .compactMap { $0 as? UIWindowScene }
    let shown = try UIWindow(
      windowScene: XCTUnwrap(scenes.first)
    )
    shown.rootViewController =
      UIHostingController(rootView: sync)
    shown.isHidden = false
    window = shown
  }

  private func record(
    _ result: String, done: Date
  ) {
    defaults.set(
      result, forKey: SyncResult.key
    )
    defaults.set(
      done.timeIntervalSinceReferenceDate,
      forKey: SyncResult.doneKey
    )
  }

  func testRewriteKeepsAFailedRefresh()
    async throws {
    let good = now - 3600
    record("failed", done: good)
    let saved = try await feed(after: show)
    window?.isHidden = true
    XCTAssertEqual(saved?.problem, .failed)
    XCTAssertEqual(saved?.updated, good)
    XCTAssertFalse(
      saved?.rows.isEmpty ?? true
    )
  }

  /// Opening the app or changing a
  /// setting saves the feed without
  /// making it newer; a refresh that
  /// finishes does, even if no row
  /// changed.
  func testOnlyAFinishedRefreshIsNewer()
    async throws {
    let morning = now - 36_000
    record("done", done: morning)
    let opened = try await feed(after: show)
    XCTAssertEqual(opened?.updated, morning)
    XCTAssertNil(opened?.problem)
    let hidden = await feed {
      defaults.set(
        true, forKey: WidgetFeed.hidesKey
      )
    }
    XCTAssertEqual(hidden?.updated, morning)
    let rows = hidden?.rows ?? []
    XCTAssertFalse(rows.isEmpty)
    XCTAssertTrue(
      rows.allSatisfy { $0.payee == nil }
    )
    let synced = await feed {
      record("done", done: now)
    }
    window?.isHidden = true
    XCTAssertEqual(synced?.updated, now)
    XCTAssertEqual(synced?.rows, rows)
  }

  /// With no refresh on record, the feed
  /// is dated when it's saved.
  func testNoRefreshOnRecord()
    async throws {
    let saved = try await feed(after: show)
    window?.isHidden = true
    XCTAssertNil(saved?.problem)
    XCTAssertEqual(saved?.updated, now)
  }
}
