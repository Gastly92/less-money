@testable import LessMoney
import SwiftData
import XCTest

/// Screen jumps in UI tests: asked for at
/// launch, and what a jump resets
/// (`AppLaunch.reset`).
@MainActor
final class AppResetTests: XCTestCase {
  private func launch(
    _ args: [String]
  ) -> AppLaunch {
    AppLaunch(arguments: args) { _ in
      try AppStore.open(inMemory: true)
    } alerts: {
      QuietAlerts()
    }
  }

  /// A UI test's launch on the overview.
  private func overview() -> AppLaunch {
    launch([
      "-uiTesting",
      "-showScreen",
      "overview",
    ])
  }

  private func count<Model: PersistentModel>(
    _: Model.Type,
    in context: ModelContext
  ) throws -> Int {
    try context.fetchCount(
      FetchDescriptor<Model>()
    )
  }

  /// The hidden screen buttons only in UI
  /// tests that ask for them.
  func testJumps() {
    XCTAssertFalse(
      launch(["-uiTesting"]).jumpable
    )
    XCTAssertTrue(
      launch([
        "-uiTesting", "-screenJumps",
      ]).jumpable
    )
    XCTAssertFalse(
      launch(["-screenJumps"]).jumpable
    )
  }

  /// A jump leaves the settings and the
  /// token as a launch on its screen
  /// does, whatever the screen before
  /// left.
  func testResetSetsTheScreenUp() throws {
    let seeded = overview()
    let defaults = seeded.defaults
    let context = try seeded.store.get()
      .mainContext
    defaults.set(true, forKey: "leftover")
    let linked = try AppLaunch.reset(
      context,
      defaults: defaults,
      for: .bankAsking
    )
    XCTAssertNil(
      defaults.object(forKey: "leftover")
    )
    XCTAssertEqual(
      defaults.string(forKey: AskPhase.key),
      AskPhase.asking.rawValue
    )
    XCTAssertNotNil(linked.tokens.read())
    let unsaved = try AppLaunch.reset(
      context,
      defaults: defaults,
      for: .widgetUnsaved
    )
    XCTAssertNil(unsaved.tokens.read())
    XCTAssertNil(
      defaults.object(forKey: AskPhase.key)
    )
    XCTAssertTrue(
      defaults.bool(
        forKey: WidgetFeed.unsavedKey
      )
    )
  }

  /// A jump stores the screen's banks in
  /// place of the last screen's.
  func testResetSeeds() throws {
    let seeded = overview()
    let defaults = seeded.defaults
    let context = try seeded.store.get()
      .mainContext
    _ = try AppLaunch.reset(
      context,
      defaults: defaults,
      for: .bankAsking
    )
    XCTAssertEqual(
      try count(Account.self, in: context),
      3
    )
    _ = try AppLaunch.reset(
      context,
      defaults: defaults,
      for: .widgetUnsaved
    )
    XCTAssertEqual(
      try count(Account.self, in: context),
      1
    )
    _ = try AppLaunch.reset(
      context,
      defaults: defaults,
      for: .overviewEmpty
    )
    XCTAssertEqual(
      try count(Account.self, in: context),
      0
    )
    XCTAssertEqual(
      try count(Entry.self, in: context), 0
    )
    XCTAssertEqual(
      try count(Bank.self, in: context), 0
    )
  }

  /// A jump sets the widget's refresh
  /// button to the new screen's token and
  /// feed: nothing with no bank, a
  /// refresh (failing, with no network)
  /// once linked, and nothing again after
  /// a jump back.
  func testJumpRebindsTheWidgetRefresh()
    async throws {
    let empty = launch([
      "-uiTesting",
      "-showScreen",
      "overviewEmpty",
    ])
    let defaults = empty.defaults
    let context = try empty.store.get()
      .mainContext
    let key = SyncResult.key
    RefreshIntent.action =
      empty.widgetRefresh
    _ = await RefreshIntent().perform()
    XCTAssertNil(
      defaults.string(forKey: key)
    )
    _ = try AppLaunch.jump(
      context,
      defaults: defaults,
      for: .bankLinked
    )
    _ = await RefreshIntent().perform()
    XCTAssertEqual(
      defaults.string(forKey: key), "failed"
    )
    _ = try AppLaunch.jump(
      context,
      defaults: defaults,
      for: .overviewEmpty
    )
    _ = await RefreshIntent().perform()
    RefreshIntent.action = nil
    XCTAssertNil(
      defaults.string(forKey: key)
    )
  }

  /// Each screen's feed file: UI tests'
  /// own, or none where saving must fail.
  func testFeedFile() {
    let none = AppLaunch
      .feed(for: .widgetUnsaved).store
    XCTAssertNil((none as? FeedFile)?.url)
    let file = AppLaunch
      .feed(for: .widget).store
    XCTAssertNotNil(
      (file as? FeedFile)?.url
    )
  }
}

/// Takes what a launch removes.
private final class QuietAlerts: Alerts {
  func removePendingNotificationRequests(
    withIdentifiers _: [String]
  ) {
    // Nothing to remove.
  }

  func removeDeliveredNotifications(
    withIdentifiers _: [String]
  ) {
    // Nothing to remove.
  }
}
