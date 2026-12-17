import Foundation

/// The app token and the backend address
/// it was saved for, kept as one Keychain
/// record, so neither is ever read without
/// the other: the token only goes there.
struct Pairing: Equatable {
  let address: URL
  let token: String

  /// What the Keychain keeps.
  var record: String {
    "\(address.absoluteString)\n\(token)"
  }
}

extension Pairing {
  /// From a saved record: the address on
  /// the first line, the token after it.
  /// Nil unless both are there and the
  /// address is https, so a record cut
  /// short is never used.
  init?(record: String) {
    let parts = record.split(
      separator: "\n",
      maxSplits: 1,
      omittingEmptySubsequences: false
    )
    guard parts.count == 2,
      !parts[1].isEmpty,
      let url = BankStatus.url(
        String(parts[0])
      )
    else {
      return nil
    }
    self.init(
      address: url, token: String(parts[1])
    )
  }
}
