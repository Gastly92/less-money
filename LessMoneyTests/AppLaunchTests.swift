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
    XCTAssertEqual(normal.screen, .overview)
    XCTAssertEqual(try count(normal), 0)
    XCTAssertEqual(
      normal.defaults, .standard
    )
    XCTAssertEqual(
      normal.writer.file.url,
      FeedFile.shared.url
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
    XCTAssertNotEqual(
      shown.writer.file.url,
      FeedFile.shared.url
    )
    let unknown = launch([
      "-uiTesting", "-showScreen", "nope",
    ])
    XCTAssertEqual(unknown.screen, .overview)
    // UI tests leave notifications alone.
    XCTAssertTrue(alerts.pending.isEmpty)
  }

  func testSeededScreensGetAccounts()
    throws {
    let counts: [ScreenID: Int] = [
      .overview: 4,
      .overviewGaps: 2,
      .overviewActivity: 1,
      .widget: 1,
      .widgetEmpty: 0,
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
      .overview: [false, false],
      .widget: [false, false],
      .widgetOn: [true, false],
      .widgetHidden: [true, true],
      .widgetEmpty: [true, false],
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
      ].map(shown.defaults.bool(forKey:))
      XCTAssertEqual(
        set, values, "\(screen)"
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
