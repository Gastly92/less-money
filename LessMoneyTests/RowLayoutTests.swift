@testable import LessMoney
import SwiftUI
import XCTest

final class RowLayoutTests: XCTestCase {
  func testStacksAtAccessibilitySizes() {
    XCTAssertFalse(RowLayout.stacks(.large))
    XCTAssertFalse(
      RowLayout.stacks(.xxxLarge)
    )
    XCTAssertTrue(
      RowLayout.stacks(.accessibility1)
    )
    // Both layouts can be made.
    _ = RowLayout.of(.large)
    _ = RowLayout.of(.accessibility1)
  }
}
