import XCTest

/// Every screen's visible text is
/// translatable (see `LocalizationCheck`).
final class LocalizationTests: XCTestCase {
  override func setUp() {
    continueAfterFailure = true
  }

  @MainActor
  func testEveryScreen() {
    let check = LocalizationCheck(
      // The system's own text: formatted
      // amounts and dates, and an error
      // description.
      systemIDs: [
        "amount", "date", "errorDetails",
      ]
    )
    check.run(ScreenID.allCases)
  }
}
