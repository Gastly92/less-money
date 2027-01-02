@testable import LessMoney
import SwiftData
import XCTest

@MainActor
final class AppLaunchTests: XCTestCase {
  /// An in-memory store, whatever is asked.
  private let memory: AppLaunch.Opener =
    { _ in
      try AppStore.open(inMemory: true)
    }

  /// What launches removed.
  private let alerts = FakeAlerts()

  private func launch(
    _ args: [String]
  ) -> AppLaunch {
    AppLaunch(
      arguments: args,
      open: memory
    ) { self.alerts }
  }

  /// How many accounts `launch` stored.
  private func count(
    _ launch: AppLaunch
  ) throws -> Int {
    try launch.store.get().mainContext
      .fetchCount(FetchDescriptor<Account>())
  }

  func testNormalLaunch() throws {
    let normal = launch([
      "-showScreen", "overviewGaps",
    ])
    XCTAssertFalse(normal.isUITesting)
    XCTAssertEqual(normal.screen, .main)
    XCTAssertEqual(try count(normal), 0)
    XCTAssertEqual(
      normal.defaults, .standard
    )
    XCTAssertTrue(
      normal.refresher.tokens is Keychain
    )
    XCTAssertEqual(
      normal.refresher.defaults, .standard
    )
    let phone = normal.writer.store
      as? FeedFile
    XCTAssertNotNil(phone)
    XCTAssertEqual(
      phone?.url, FeedFile.shared.url
    )
    // Only 0.0.1's reminder goes.
    XCTAssertEqual(
      alerts.pending, [["daily"]]
    )
    XCTAssertEqual(
      alerts.delivered, [["daily"]]
    )
  }

  func testUITestsPickAScreen() throws {
    let shown = launch([
      "-uiTesting",
      "-showScreen",
      "overviewEmpty",
    ])
    XCTAssertTrue(shown.isUITesting)
    XCTAssertEqual(
      shown.screen, .overviewEmpty
    )
    XCTAssertEqual(try count(shown), 0)
    XCTAssertNotEqual(
      shown.defaults, .standard
    )
    XCTAssertTrue(
      shown.refresher.tokens is MemoryTokens
    )
    XCTAssertNil(shown.refresher.pairing)
    let file = shown.writer.store
      as? FeedFile
    XCTAssertNotNil(file?.url)
    XCTAssertNotEqual(
      file?.url, FeedFile.shared.url
    )
    let unknown = launch([
      "-uiTesting", "-showScreen", "nope",
    ])
    XCTAssertEqual(unknown.screen, .main)
    // UI tests leave notifications alone.
    XCTAssertTrue(alerts.pending.isEmpty)
  }

  func testSeededScreensGetAccounts()
    throws {
    let counts: [ScreenID: Int] = [
      .main: 1,
      .overview: 4,
      .spending: 2,
      .spendingCurrencies: 3,
      .spendingEmpty: 0,
      .spendingPreparing: 2,
      .spendingSignIn: 3,
      .spendingFailed: 0,
      .recurring: 1,
      .recurringLate: 1,
      .recurringEmpty: 0,
      .overviewOpen: 4,
      .overviewGaps: 2,
      .overviewStale: 2,
      .overviewActivity: 1,
      .widget: 1,
      .widgetEmpty: 0,
      .overviewLinked: 3,
      .overviewAsking: 3,
      .overviewUnasked: 3,
      .bankLinked: 3,
      .bankProblems: 3,
      .bankAsking: 3,
      .bank: 0,
    ]
    for (screen, expected) in counts {
      let seeded = launch([
        "-uiTesting",
        "-showScreen",
        screen.rawValue,
      ])
      XCTAssertEqual(
        try count(seeded), expected
      )
    }
    let asked = launch([
      "-uiTesting",
      "-showScreen",
      "overviewEmpty",
      "-seedData",
    ])
    XCTAssertEqual(try count(asked), 4)
  }

  /// Widget screens set the widget's
  /// settings up; the rest leave it off.
  func testWidgetScreensSetItUp() {
    let expected: [ScreenID: [Bool]] = [
      .overview: [false, false, false],
      .widget: [false, false, false],
      .widgetOn: [true, false, false],
      .widgetHidden: [true, true, false],
      .widgetEmpty: [true, false, false],
      .widgetUnsaved: [true, true, true],
      .widgetNamed: [true, false, false],
    ]
    for (screen, values) in expected {
      let shown = launch([
        "-uiTesting",
        "-showScreen",
        screen.rawValue,
      ])
      let set = [
        WidgetFeed.onKey,
        WidgetFeed.hidesKey,
        WidgetFeed.unsavedKey,
      ].map(shown.defaults.bool(forKey:))
      XCTAssertEqual(
        set, values, "\(screen)"
      )
    }
    // Saving keeps failing there.
    let unsaved = launch([
      "-uiTesting",
      "-showScreen",
      "widgetUnsaved",
    ])
    let file = unsaved.writer.store
      as? FeedFile
    XCTAssertNotNil(file)
    XCTAssertNil(file?.url)
  }

  /// Linked screens get a token and the
  /// backend's address, and say how the
  /// last refresh went.
  func testLinkedScreensSetUp() {
    let expected: [ScreenID: String?] = [
      .bank: nil,
      .bankLinked: "done",
      .bankProblems: "failed",
      .bankAsking: "done",
      .overviewLinked: "failed",
      .overviewAsking: "done",
      .overviewUnasked: "done",
    ]
    let asked: [ScreenID] = [
      .bankAsking, .overviewAsking,
    ]
    for (screen, result) in expected {
      let shown = launch([
        "-uiTesting",
        "-showScreen",
        screen.rawValue,
      ])
      let defaults = shown.defaults
      XCTAssertEqual(
        defaults.string(
          forKey: SyncResult.key
        ),
        result,
        "\(screen)"
      )
      XCTAssertEqual(
        shown.refresher.pairing?.token,
        result == nil ? nil : "ui-test"
      )
      XCTAssertEqual(
        defaults.string(
          forKey: AskPhase.key
        ),
        asked.contains(screen)
          ? "asking" : nil,
        "\(screen)"
      )
      XCTAssertEqual(
        defaults.bool(
          forKey: SyncResult.unaskedKey
        ),
        screen == .overviewUnasked,
        "\(screen)"
      )
    }
  }

  func testStoreErrorScreenFails() {
    let failed = launch([
      "-uiTesting",
      "-showScreen",
      "storeError",
    ])
    XCTAssertThrowsError(
      try failed.store.get()
    )
    XCTAssertNil(failed.widgetRefresh)
  }

  /// The widget's refresh button uses
  /// the launch's refresher and feed: in
  /// UI tests there's no network, so the
  /// feed says the refresh failed.
  func testWidgetRefreshUsesTheLaunch()
    async {
    let linked = launch([
      "-uiTesting",
      "-showScreen",
      "bankLinked",
    ])
    let time = TestScreens.now
    await linked.widgetRefresh?(time)
    let feed = linked.writer.store.read()
    XCTAssertEqual(
      feed?.problem, .failed
    )
    XCTAssertEqual(
      linked.defaults.string(
        forKey: SyncResult.key
      ),
      "failed"
    )
  }
}

/// Records what a launch removes.
private final class FakeAlerts: Alerts {
  private(set) var pending: [[String]] = []
  private(set) var delivered: [[String]] = []

  func removePendingNotificationRequests(
    withIdentifiers ids: [String]
  ) {
    pending.append(ids)
  }

  func removeDeliveredNotifications(
    withIdentifiers ids: [String]
  ) {
    delivered.append(ids)
  }
}
