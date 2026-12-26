@testable import LessMoney
import XCTest

/// Keeping the app token: the Keychain's
/// calls, faked, and the store UI tests
/// use.
@MainActor
final class TokensTests: XCTestCase {
  private let group = WidgetFeed.group
  /// What the fake Keychain holds, by
  /// access group ("own": the app's).
  private var held: [String: Data] = [:]
  /// The groups it won't save in.
  private var refused: Set<String> = []
  private var added: [[String: Any]] = []
  private var removed = 0

  private func place(
    _ query: CFDictionary
  ) -> String? {
    let fields = query as? [String: Any]
    return fields?[
      kSecAttrAccessGroup as String
    ] as? String
  }

  private func keychain() -> Keychain {
    Keychain(
      add: { query, _ in
        let fields = query
          as? [String: Any] ?? [:]
        self.added.append(fields)
        let place = self.place(query)
          ?? "own"
        if self.refused.contains(place) {
          return errSecMissingEntitlement
        }
        self.held[place] = fields[
          kSecValueData as String
        ] as? Data
        return errSecSuccess
      },
      copy: { query, found in
        let data = self.place(query).map {
          self.held[$0]
        } ?? self.held.values.first
        found?.pointee = data.map {
          $0 as CFTypeRef
        }
        return data == nil
          ? errSecItemNotFound
          : errSecSuccess
      },
      remove: { _ in
        self.removed += 1
        self.held = [:]
        return errSecSuccess
      }
    )
  }

  func testSavesWhereTheWidgetReads()
    throws {
    let keys = keychain()
    XCTAssertTrue(keys.save("t0"))
    let sent = try XCTUnwrap(added.last)
    XCTAssertEqual(added.count, 1)
    XCTAssertEqual(
      sent[kSecValueData as String]
        as? Data,
      Data("t0".utf8)
    )
    XCTAssertEqual(
      sent[kSecAttrAccessible as String]
        as? String,
      "cku"
    )
    XCTAssertEqual(
      sent[kSecAttrAccount as String]
        as? String,
      "backendToken"
    )
    XCTAssertEqual(
      held, [group: Data("t0".utf8)]
    )
    // An older token goes first.
    XCTAssertEqual(removed, 1)
    XCTAssertEqual(keys.read(), "t0")
    XCTAssertEqual(
      SharedToken.read(
        SharedToken.shared
      ) { _, found in
        found?.pointee =
          self.held[self.group].map {
            $0 as CFTypeRef
          }
        return errSecSuccess
      },
      "t0"
    )
  }

  /// A build without the App Group keeps
  /// the token in the app's own place.
  func testSavesWithoutTheGroup() {
    refused = [group]
    let keys = keychain()
    XCTAssertTrue(keys.save("t0"))
    XCTAssertEqual(
      held, ["own": Data("t0".utf8)]
    )
    XCTAssertEqual(keys.read(), "t0")
  }

  func testSaveCanFail() {
    refused = [group, "own"]
    XCTAssertFalse(keychain().save("t0"))
    XCTAssertNil(keychain().read())
  }

  /// A token saved before the widget read
  /// it is copied to where the widget
  /// can, with no need to enter it again.
  func testReadSharesAnOlderToken() {
    held = ["own": Data("t0".utf8)]
    let keys = keychain()
    XCTAssertEqual(keys.read(), "t0")
    XCTAssertEqual(
      held[group], Data("t0".utf8)
    )
    XCTAssertNotNil(held["own"])
    XCTAssertEqual(added.count, 1)
    XCTAssertEqual(keys.read(), "t0")
    XCTAssertEqual(added.count, 1)
  }

  func testDeletes() {
    held = [
      "own": Data("t0".utf8),
      group: Data("t0".utf8),
    ]
    keychain().delete()
    XCTAssertEqual(removed, 1)
    XCTAssertNil(keychain().read())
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
