import Foundation
import Security

/// Where the app token is kept: the
/// Keychain, or memory in tests.
@MainActor
protocol TokenStore {
  func read() -> String?
  /// Whether it was saved.
  func save(_ token: String) -> Bool
  func delete()
}

/// The token in the Keychain, readable
/// once the iPhone has been unlocked after
/// starting, and only on this iPhone (a
/// backup restored to another leaves it
/// out). The Keychain's calls are passed
/// in, so tests can fake them.
@MainActor
struct Keychain: TokenStore {
  /// `SecItemAdd`'s and
  /// `SecItemCopyMatching`'s shape.
  typealias Call = (
    CFDictionary,
    UnsafeMutablePointer<CFTypeRef?>?
  ) -> OSStatus
  /// `SecItemDelete`'s shape.
  typealias Delete = (CFDictionary)
    -> OSStatus

  private let add: Call
  private let copy: Call
  private let remove: Delete

  init(
    add: @escaping Call = SecItemAdd,
    copy: @escaping Call =
      SecItemCopyMatching,
    remove: @escaping Delete = SecItemDelete
  ) {
    self.add = add
    self.copy = copy
    self.remove = remove
  }

  /// `kSecAttrAccessibleAfterFirstUnlock`
  /// `ThisDeviceOnly`, by its value: the
  /// constant's name alone is longer than
  /// a line here.
  static let deviceOnly = "cku" as CFString

  /// Which Keychain item holds it.
  private var item: [String: Any] {
    [
      kSecClass as String:
        kSecClassGenericPassword,
      kSecAttrService as String:
        "com.gastly92.lessmoney",
      kSecAttrAccount as String:
        "backendToken",
    ]
  }

  func read() -> String? {
    var query = item
    query[kSecReturnData as String] = true
    query[kSecMatchLimit as String] =
      kSecMatchLimitOne
    var found: CFTypeRef?
    guard copy(query as CFDictionary, &found)
      == errSecSuccess,
      let data = found as? Data
    else {
      return nil
    }
    return String(
      decoding: data, as: UTF8.self
    )
  }

  func save(_ token: String) -> Bool {
    delete()
    var query = item
    query[kSecValueData as String] =
      Data(token.utf8)
    query[kSecAttrAccessible as String] =
      Self.deviceOnly
    return add(query as CFDictionary, nil)
      == errSecSuccess
  }

  func delete() {
    _ = remove(item as CFDictionary)
  }
}

/// The token in memory, for UI and snapshot
/// tests: they never touch the Keychain.
@MainActor
final class MemoryTokens: TokenStore {
  private var token: String?

  init(_ token: String? = nil) {
    self.token = token
  }

  func read() -> String? {
    token
  }

  func save(_ token: String) -> Bool {
    self.token = token
    return true
  }

  func delete() {
    token = nil
  }
}
