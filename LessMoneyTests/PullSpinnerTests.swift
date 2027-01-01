@testable import LessMoney
import SwiftUI
import XCTest

/// The pull's spinner isn't drawn.
@MainActor
final class PullSpinnerTests: XCTestCase {
  private func control(
    in view: UIView
  ) -> UIRefreshControl? {
    view as? UIRefreshControl
      ?? view.subviews
      .compactMap { control(in: $0) }
      .first
  }

  /// iOS's own control, in a list SwiftUI
  /// makes, takes the clear color.
  func testIsClear() throws {
    PullSpinner.hide()
    let list = List { Text("A") }
      .refreshable { await Task.yield() }
    let window = UIWindow(
      frame: CGRect(
        x: 0, y: 0, width: 390, height: 800
      )
    )
    window.rootViewController =
      UIHostingController(rootView: list)
    window.isHidden = false
    window.layoutIfNeeded()
    let found = try XCTUnwrap(
      control(in: window)
    )
    XCTAssertEqual(
      found.tintColor.cgColor.alpha, 0
    )
  }
}
