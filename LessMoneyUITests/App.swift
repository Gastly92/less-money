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

  /// Shows `screen` by a jump within this
  /// app, or fails: for tests of the jump
  /// itself, as `show` launches the app
  /// again when a jump fails.
  @MainActor
  func jump(
    to screen: ScreenID,
    file: StaticString = #filePath,
    line: UInt = #line
  ) {
    ScreenJumping.jump(
      to: screen.rawValue,
      in: self,
      file: file,
      line: line
    )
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

  /// The first button whose label holds
  /// `text`: a tappable row reads as one
  /// label of all its texts.
  @MainActor
  func row(_ text: String) -> XCUIElement {
    buttons.matching(
      NSPredicate(
        format: "label CONTAINS %@", text
      )
    )
    .firstMatch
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
