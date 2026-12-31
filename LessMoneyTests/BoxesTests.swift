@testable import LessMoney
import SwiftUI
import XCTest

/// The pulse around a list's boxes while a
/// refresh runs: where they are, and where
/// the light is.
@MainActor
final class BoxesTests: XCTestCase {
  /// A box goes around its rows, and only
  /// those it still has.
  func testOutlines() {
    let boxes = Boxes()
    XCTAssertTrue(boxes.outlines.isEmpty)
    let (first, last) = (UUID(), UUID())
    let row = CGRect(
      x: 16, y: 100, width: 300, height: 40
    )
    let below = row.offsetBy(dx: 0, dy: 40)
    boxes.place(first, in: "b", at: row)
    boxes.place(last, in: "b", at: below)
    boxes.place(UUID(), in: "a", at: row)
    XCTAssertEqual(
      boxes.outlines.map(\.id), ["a", "b"]
    )
    XCTAssertEqual(
      boxes.outlines.last?.frame,
      row.union(below)
    )
    boxes.remove(first)
    XCTAssertEqual(
      boxes.outlines.last?.frame, below
    )
  }

  /// Once around each period, and held
  /// still for pictures.
  func testTurn() {
    let start = Date(
      timeIntervalSinceReferenceDate:
        Pulse.period * 10
    )
    for part in [0.25, 0.5, 0.75] {
      let time = start + Pulse.period * part
      XCTAssertEqual(
        Pulse.turn(at: time),
        part,
        accuracy: 0.001
      )
    }
    XCTAssertEqual(Pulse.turn(at: nil), 0.9)
  }

  func testRadius() {
    let round = [18, 26].map(
      Pulse.radius(onOS:)
    )
    XCTAssertEqual(round, [10, 26])
  }

  /// Unless told, no refresh runs and the
  /// pulse moves.
  func testDefaults() {
    let values = EnvironmentValues()
    XCTAssertNil(values.boxes)
    XCTAssertFalse(values.isStill)
  }
}
