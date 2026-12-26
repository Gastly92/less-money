import Foundation
import Security

/// The Keychain item that holds the app
/// token and its address (`Pairing`'s
/// record), and reading it from the App
/// Group's access group, where the widget
/// can too. An App Group's name works as
/// a Keychain access group with no
/// entitlement of its own. The record
/// stays in the Keychain, never in the
/// group's files or settings.
enum SharedToken {
  /// `SecItemAdd`'s and
  /// `SecItemCopyMatching`'s shape.
  typealias Call = (
    CFDictionary,
    UnsafeMutablePointer<CFTypeRef?>?
  ) -> OSStatus

  /// Which Keychain item holds it, in
  /// whatever access group.
  static var item: [String: Any] {
    [
      kSecClass as String:
        kSecClassGenericPassword,
      kSecAttrService as String:
        "com.gastly92.lessmoney",
      kSecAttrAccount as String:
        "backendToken",
    ]
  }

  /// The item in the access group the
  /// app and the widget share.
  static var shared: [String: Any] {
    var query = item
    query[kSecAttrAccessGroup as String] =
      WidgetFeed.group
    return query
  }

  /// The record `query` finds, with the
  /// Keychain's `copy`.
  static func read(
    _ query: [String: Any],
    copy: Call
  ) -> String? {
    var query = query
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
      bytes: data, encoding: .utf8
    )
  }
}
