import ScreenTests
import XCTest

/// A jump opens a screen afresh, within
/// the same launch, whatever was done on
/// the one before (`ScreenHost`,
/// `AppLaunch.reset`). Strict: a jump
/// that failed, with the app launched
/// again instead, fails here (`App.jump`).
final class JumpTests: XCTestCase {
  /// The widget turned on on one screen,
  /// a jump to the same screen has it
  /// off again, and counts as one more
  /// jump.
  @MainActor
  func testJumpStartsAfresh() {
    let app = App.show(.widget)
    let hide = app.switches[
      "Hide payees and amounts"
    ]
    XCTAssertTrue(turnOn(app))
    XCTAssertTrue(hide.appears())
    let again = App.jump(
      to: .widget, in: app
    )
    XCTAssertTrue(
      again.switches["Show transactions"]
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

  /// A launch isn't taken for a jump:
  /// with the app forgotten, `show`
  /// launches it again, as it does when
  /// a jump fails, and `App.jump` fails.
  @MainActor
  func testLaunchIsNoJump() {
    let app = App.show(.overviewEmpty)
    ScreenJumping.forget()
    XCTExpectFailure("A launch, no jump") {
      let shown = App.jump(
        to: .bank, in: app
      )
      XCTAssertEqual(shown.jumps, 0)
    }
  }
}
