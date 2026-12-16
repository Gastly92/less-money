@testable import LessMoney
import XCTest

/// Keeping the app token: the Keychain's
/// calls, faked, and the store UI tests
/// use.
@MainActor
final class TokensTests: XCTestCase {
  /// What the fake Keychain was asked.
  private var added: [String: Any] = [:]
  private var asked: [String: Any] = [:]
  private var removed = 0

  private func keychain(
    status: OSStatus = errSecSuccess,
    holds: Data? = nil
  ) -> Keychain {
    Keychain(
      add: { query, _ in
        self.added = query as? [String: Any]
          ?? [:]
        return status
      },
      copy: { query, found in
        self.asked = query as? [String: Any]
          ?? [:]
        found?.pointee = holds.map {
          $0 as CFTypeRef
        }
        return holds == nil
          ? errSecItemNotFound : status
      },
      remove: { _ in
        self.removed += 1
        return errSecSuccess
      }
    )
  }

  func testSavesOnThisPhoneOnly() {
    let keys = keychain()
    XCTAssertTrue(keys.save("t0"))
    XCTAssertEqual(
      added[kSecValueData as String]
        as? Data,
      Data("t0".utf8)
    )
    XCTAssertEqual(
      added[kSecAttrAccessible as String]
        as? String,
      "cku"
    )
    XCTAssertEqual(
      added[kSecAttrAccount as String]
        as? String,
      "backendToken"
    )
    // An older token goes first.
    XCTAssertEqual(removed, 1)
  }

  func testSaveCanFail() {
    let keys = keychain(
      status: errSecDuplicateItem
    )
    XCTAssertFalse(keys.save("t0"))
  }

  func testReads() {
    let keys = keychain(
      holds: Data("t0".utf8)
    )
    XCTAssertEqual(keys.read(), "t0")
    let returns = asked[
      kSecReturnData as String
    ] as? Bool
    XCTAssertTrue(returns ?? false)
    XCTAssertNil(keychain().read())
  }

  func testDeletes() {
    keychain().delete()
    XCTAssertEqual(removed, 1)
  }

  func testMemory() {
    let memory = MemoryTokens()
    XCTAssertNil(memory.read())
    XCTAssertTrue(memory.save("t0"))
    XCTAssertEqual(memory.read(), "t0")
    memory.delete()
    XCTAssertNil(memory.read())
  }
}
