@testable import LessMoney
import XCTest

/// The line under the main screens'
/// titles.
@MainActor
final class StatusLineTests: XCTestCase {
  private let now = TestScreens.now

  private func line(
    _ result: String,
    ago: TimeInterval? = 60,
    unasked: Bool = false,
    phase: String = ""
  ) -> BankStatus.Line? {
    let time = now
      .timeIntervalSinceReferenceDate
    return BankStatus(
      banks: [],
      accounts: [],
      result: result,
      syncedAt: ago.map { time - $0 } ?? 0,
      unasked: unasked,
      phase: phase
    )
    .line(now: now)
  }

  /// When it was updated: the time alone
  /// today, with the day before that.
  func testUpdated() {
    let time = (now - 60).formatted(
      .dateTime.hour().minute()
    )
    XCTAssertEqual(
      line("done"),
      .init(text: "Updated \(time)")
    )
    let old = (now - 172_800).formatted(
      BankStatus.time
    )
    XCTAssertEqual(
      line("done", ago: 172_800),
      .init(text: "Updated \(old)")
    )
  }

  /// A refresh under way is all it says.
  func testUpdating() {
    for phase in ["asking", "refreshing"] {
      XCTAssertEqual(
        line("failed", phase: phase),
        .init(text: "Updating…")
      )
    }
    XCTAssertNotEqual(
      line("failed", phase: "asked")?.text,
      "Updating…"
    )
  }

  func testProblems() {
    let time = (now - 60).formatted(
      .dateTime.hour().minute()
    )
    for result in ["failed", "refused"] {
      XCTAssertEqual(
        line(result),
        .init(
          text: "Couldn't update · last "
            + "updated \(time)",
          isProblem: true
        )
      )
      XCTAssertEqual(
        line(result, ago: nil)?.text,
        "Couldn't update"
      )
    }
    for result in ["done", "preparing"] {
      XCTAssertEqual(
        line(result, unasked: true),
        .init(
          text: "Couldn't ask every bank",
          isProblem: true
        )
      )
    }
    XCTAssertEqual(
      line("preparing"),
      .init(text: "Getting transactions")
    )
  }

  /// Nothing before the first refresh.
  func testNothingYet() {
    XCTAssertNil(line("", ago: nil))
  }
}
