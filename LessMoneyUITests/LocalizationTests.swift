import ScreenTests
import XCTest

/// Every screen's visible text is
/// translatable (the template's shared
/// `LocalizationCheck`).
final class LocalizationTests: XCTestCase {
  /// Launches on `screen` with `arguments`.
  @MainActor
  private func launch(
    _ screen: ScreenID,
    _ arguments: [String]
  ) -> App {
    App.start(
      screen: screen,
      arguments: arguments
    )
  }

  override func setUp() {
    continueAfterFailure = true
  }

  @MainActor
  func testEveryScreen() {
    let check = LocalizationCheck(
      // The system's own text (formatted
      // amounts and dates, an error
      // description), and names banks send.
      systemIDs: [
        "amount", "date", "errorDetails",
        "bankText",
      ]
    )
    // One launch for the screens, jumping
    // between them (a failed jump fails
    // its screen); the store error opens
    // through the real failure at launch.
    let jumped = ScreenID.allCases.filter {
      $0 != .storeError
    }
    check.run(jumped, launch: launch)
    check.run([.storeError], launch: launch)
  }
}
