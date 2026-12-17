@testable import LessMoney
import XCTest

/// The token and its address as one saved
/// record: read back whole, or not at all.
final class PairingTests: XCTestCase {
  func testRecordReadsBack() throws {
    let url = try XCTUnwrap(
      URL(string: "https://x.example")
    )
    let saved = Pairing(
      address: url, token: "t0"
    )
    XCTAssertEqual(
      saved.record, "https://x.example\nt0"
    )
    XCTAssertEqual(
      Pairing(record: saved.record), saved
    )
  }

  /// A record without both parts, or with
  /// an address that isn't https, is never
  /// used.
  func testIncompleteRecordsFail() {
    let bad = [
      "", "t0", "https://x.example",
      "https://x.example\n", "\nt0",
      "http://x.example\nt0",
    ]
    for record in bad {
      XCTAssertNil(
        Pairing(record: record), record
      )
    }
  }
}
