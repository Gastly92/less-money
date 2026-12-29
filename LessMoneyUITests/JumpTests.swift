import XCTest

/// A jump opens a screen afresh, within
/// the same launch, whatever was done on
/// the one before (`ScreenHost`,
/// `AppLaunch.reset`). Strict: a jump
/// that fails, fails here (`app.jump`),
/// with no launch in its place.
final class JumpTests: XCTestCase {
  /// The widget turned on on one screen,
  /// a jump to the same screen has it
  /// off again.
  @MainActor
  func testJumpStartsAfresh() {
    let app = App.show(.widget)
    let hide = app.switches[
      "Hide payees and amounts"
    ]
    XCTAssertTrue(turnOn(app))
    XCTAssertTrue(hide.appears())
    app.jump(to: .widget)
    XCTAssertTrue(
      app.switches["Show transactions"]
        .appears()
    )
    XCTAssertFalse(hide.exists)
  }

  /// Taps Show transactions' switch, at
  /// the row's trailing end, and says
  /// whether the row was there.
  @MainActor
  private func turnOn(_ app: App) -> Bool {
    let show = app.switches[
      "Show transactions"
    ]
    guard show.appears() else {
      return false
    }
    show.coordinate(
      withNormalizedOffset: CGVector(
        dx: 0.95, dy: 0.5
      )
    )
    .tap()
    return true
  }
}
