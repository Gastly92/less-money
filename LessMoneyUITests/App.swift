import ScreenTests
import XCTest

/// The app under test.
typealias App = XCUIApplication

extension XCUIApplication {
  /// US English and UTC, whatever the
  /// simulator is set to, so dates and
  /// numbers read the same on every runner
  /// (the scheme sets the same for unit and
  /// snapshot tests in `project.yml`).
  static let fixedRegion = [
    "-AppleLanguages", "(en)",
    "-AppleLocale", "en_US",
  ]

  /// Launches the app for a UI test with
  /// `-uiTesting` (the app turns off
  /// animations).
  @MainActor
  static func start(
    arguments: [String] = []
  ) -> XCUIApplication {
    let app = XCUIApplication()
    app.launchArguments = ["-uiTesting"]
      + fixedRegion + arguments
    app.launchEnvironment["TZ"] = "UTC"
    // This launch replaces the app `show`
    // jumps within.
    ScreenJumping.forget()
    app.launch()
    return app
  }

  /// Shows `screen` with its data, settings,
  /// token and feed file, as a launch on
  /// it would: by a jump in the app an
  /// earlier `show` launched (a launch
  /// takes 10-15 s on CI), or with a new
  /// launch when there's none or the jump
  /// fails, which is logged (the
  /// template's `ScreenJumping`).
  @MainActor
  static func show(
    _ screen: ScreenID
  ) -> XCUIApplication {
    ScreenJumping.show(screen.rawValue) {
      start(
        screen: screen,
        arguments: ScreenJumping.arguments
      )
    }
  }

  /// Shows `screen` as `show` does, but
  /// only by a jump within `app`, for
  /// tests of the jump itself: fails when
  /// the jump failed and `show` launched
  /// the app instead, as a launch's count
  /// of jumps starts again at 0.
  @MainActor
  @discardableResult
  static func jump(
    to screen: ScreenID,
    in app: XCUIApplication,
    file: StaticString = #filePath,
    line: UInt = #line
  ) -> XCUIApplication {
    let before = app.jumps ?? 0
    let shown = show(screen)
    XCTAssertEqual(
      shown.jumps,
      before + 1,
      "No jump to \(screen.rawValue)",
      file: file,
      line: line
    )
    return shown
  }

  /// The jumps so far in this launch,
  /// from the hidden jump toggle (its
  /// value: "bank 2"), or nil without it.
  @MainActor
  var jumps: Int? {
    let toggle = buttons["jumps"]
    guard toggle.exists,
      let value = toggle.value as? String,
      let count = value
        .split(separator: " ").last
    else { return nil }
    return Int(count)
  }

  /// Launches straight into one screen
  /// (`-showScreen <id>`; see the app's
  /// `ScreenID` and `ScreenHost`).
  @MainActor
  static func start(
    screen: ScreenID,
    arguments: [String] = []
  ) -> XCUIApplication {
    let show = [
      "-showScreen", screen.rawValue,
    ]
    return start(arguments: show + arguments)
  }

  /// A static text, by label or identifier.
  @MainActor
  func text(_ id: String) -> XCUIElement {
    staticTexts[id]
  }

  /// A button, by label or identifier.
  @MainActor
  func button(_ id: String) -> XCUIElement {
    buttons[id]
  }

  /// A navigation bar, by title.
  @MainActor
  func bar(_ id: String) -> XCUIElement {
    navigationBars[id]
  }
}

extension XCUIElement {
  /// Waits up to `seconds` for the element
  /// to exist.
  @MainActor
  func appears(
    within seconds: TimeInterval = 5
  ) -> Bool {
    waitForExistence(timeout: seconds)
  }
}
