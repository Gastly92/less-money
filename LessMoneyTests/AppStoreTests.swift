@testable import LessMoney
import Posters
import SwiftUI
import XCTest

/// The App Store screenshots
/// (`AppStoreShots`), from the same screens
/// as the snapshots. The images in
/// `__Snapshots__/AppStoreTests/` are the
/// ones to upload. Search results show the
/// first three, so put the strongest first.
/// None shows the tab bar: its glass comes
/// out a shade different now and then, too
/// much for a picture this large.
@MainActor
final class AppStoreTests: XCTestCase {
  /// The icon's colors (`app-icon.sh`),
  /// violet at the top so white text on it
  /// reads well.
  private static let colors = [
    Color(
      red: 0.545, green: 0.173, blue: 0.961
    ),
    Color(red: 0, green: 0.706, blue: 0.941),
  ]

  func testScreenshots() throws {
    guard try SnapshotOS.matches() else {
      return
    }
    let overview = try TestScreens.page(
      .overview
    )
    let spending = try TestScreens.page(
      .spending
    )
    let gaps = try TestScreens.page(
      .overviewGaps
    )
    let widget = try TestScreens.page(
      .widgetOn
    )
    try AppStoreShots.check(
      [
        Shot(
          name: "1-overview",
          caption:
            "Every balance in one place",
          view: overview
        ),
        Shot(
          name: "2-gaps",
          caption: "See what's out of date",
          view: gaps,
          dark: true
        ),
        Shot(
          name: "3-widget",
          caption:
            "Recent spending at a glance",
          view: widget
        ),
        Shot(
          name: "4-spending",
          caption: "Money in, money out",
          view: spending
        ),
      ],
      colors: Self.colors
    )
  }

  /// A poster that couldn't be drawn fails
  /// the test, and what stands in for it
  /// is never kept as the image.
  func testUndrawnPosterFails() throws {
    let png = FileManager.default
      .temporaryDirectory
      .appending(path: "undrawn.png")
    let size = try XCTUnwrap(
      PosterSize.all.first
    )
    try XCTExpectFailure("No poster") {
      let image = AppStoreShots.drawn(nil)
      try XCTUnwrap(image.pngData())
        .write(to: png)
      try AppStoreShots.verify(
        "undrawn",
        at: png,
        size: size
      )
    }
    XCTAssertFalse(
      FileManager.default.fileExists(
        atPath: png.path
      )
    )
  }
}
