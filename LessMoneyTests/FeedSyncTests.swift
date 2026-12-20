@testable import LessMoney
import SwiftData
import SwiftUI
import XCTest

/// The feed the open app saves: after a
/// refresh that failed it stays marked
/// and dated when one last worked.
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

  /// Shows `FeedSync` and waits for it
  /// to save the feed.
  private func saved() async throws
    -> WidgetFeed? {
    let done = expectation(
      description: "feed saved"
    )
    done.assertForOverFulfill = false
    let store = try AppStore.open(
      inMemory: true
    )
    let sync = FeedSync(
      writer: FeedWriter(store: file) {
        done.fulfill()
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
    await fulfillment(
      of: [done], timeout: 10
    )
    shown.isHidden = true
    return file.read()
  }

  func testRewriteKeepsAFailedRefresh()
    async throws {
    let good = now - 3600
    defaults.set(
      true, forKey: WidgetFeed.onKey
    )
    defaults.set(
      "failed", forKey: SyncResult.key
    )
    defaults.set(
      good.timeIntervalSinceReferenceDate,
      forKey: SyncResult.doneKey
    )
    let feed = try await saved()
    XCTAssertEqual(feed?.problem, .failed)
    XCTAssertEqual(feed?.updated, good)
    XCTAssertTrue(feed?.isOn ?? false)
  }

  func testRewriteAfterAGoodRefresh()
    async throws {
    defaults.set(
      "done", forKey: SyncResult.key
    )
    let feed = try await saved()
    XCTAssertNil(feed?.problem)
    XCTAssertEqual(feed?.updated, now)
  }
}
