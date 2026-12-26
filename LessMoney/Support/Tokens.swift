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
/// out). Kept where the widget can read
/// it too (`SharedToken`). The Keychain's
/// calls are passed in, so tests can fake
/// them.
@MainActor
struct Keychain: TokenStore {
  /// `SecItemAdd`'s and
  /// `SecItemCopyMatching`'s shape.
  typealias Call = SharedToken.Call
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

  /// The token. One saved before the
  /// widget read it (0.7.4 and earlier)
  /// is copied to where the widget can,
  /// the first time it's read; the app's
  /// own copy stays, and removing the
  /// token removes both.
  func read() -> String? {
    let shared = SharedToken.read(
      SharedToken.shared, copy: copy
    )
    if let shared {
      return shared
    }
    let old = SharedToken.read(
      SharedToken.item, copy: copy
    )
    if let old {
      _ = keep(old, in: SharedToken.shared)
    }
    return old
  }

  /// Kept where the widget can read it;
  /// in a build without the App Group,
  /// the app's own place, as before.
  func save(_ token: String) -> Bool {
    delete()
    return keep(
      token, in: SharedToken.shared
    ) || keep(token, in: SharedToken.item)
  }

  /// Removes it, wherever it's kept.
  func delete() {
    _ = remove(
      SharedToken.item as CFDictionary
    )
  }

  private func keep(
    _ token: String,
    in item: [String: Any]
  ) -> Bool {
    var query = item
    query[kSecValueData as String] =
      Data(token.utf8)
    query[kSecAttrAccessible as String] =
      Self.deviceOnly
    return add(query as CFDictionary, nil)
      == errSecSuccess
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
