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

  private func launch(
    _ args: [String]
  ) -> AppLaunch {
    AppLaunch(arguments: args, open: memory)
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
    let unknown = launch([
      "-uiTesting", "-showScreen", "nope",
    ])
    XCTAssertEqual(unknown.screen, .overview)
  }

  func testSeededScreensGetAccounts()
    throws {
    let counts: [ScreenID: Int] = [
      .overview: 4,
      .overviewGaps: 2,
      .overviewActivity: 1,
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
