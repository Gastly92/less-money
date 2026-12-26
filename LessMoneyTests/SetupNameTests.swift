@testable import LessMoney
import XCTest

/// The made-up ID that names the saved
/// token for the widget's own rows.
@MainActor
final class SetupNameTests: XCTestCase {
  private let defaults = UserDefaults(
    suiteName: "setup.\(UUID())"
  ) ?? .standard

  private func refresher(
    token: String? = "t0"
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(
        token.map {
          "https://x.example\n\($0)"
        }
      ),
      defaults: defaults,
      transport: NoNetwork()
    )
  }

  /// Each saved token gets a made-up ID
  /// of its own, also one saved before
  /// 0.7.5; with none, there's none.
  func testNamesEachSavedToken() {
    let key = WidgetFeed.setupKey
    let old = refresher()
    let first = defaults.string(forKey: key)
    XCTAssertNotNil(first)
    // Kept from launch to launch.
    _ = refresher()
    XCTAssertEqual(
      defaults.string(forKey: key), first
    )
    XCTAssertTrue(
      old.save(
        token: "t1",
        address: "https://y.example"
      )
    )
    let second = defaults.string(
      forKey: key
    )
    XCTAssertNotNil(second)
    XCTAssertNotEqual(second, first)
    old.removeToken()
    XCTAssertNil(
      defaults.string(forKey: key)
    )
    _ = refresher(token: nil)
    XCTAssertNil(
      defaults.string(forKey: key)
    )
  }
}
