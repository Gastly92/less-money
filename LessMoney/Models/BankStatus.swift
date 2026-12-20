import Foundation

/// How the last refresh went, kept in
/// settings for the screens to show.
enum SyncResult: String {
  /// Every reachable bank is up to date.
  case done
  /// The backend or a bank couldn't be
  /// reached.
  case failed
  /// The backend didn't accept the token.
  case refused
  /// It worked, but Plaid hasn't got a
  /// newly linked bank's transactions yet.
  case preparing
  /// It worked, and the banks were asked
  /// for their newest transactions:
  /// further refreshes follow.
  case asked

  /// The setting with the last result.
  static let key = "syncResult"
  /// The setting with when the last
  /// refresh that worked ended (seconds
  /// since 2001; 0 for never).
  static let timeKey = "syncedAt"
  /// The setting that says a bank
  /// couldn't be asked for its newest
  /// transactions in the last refresh on
  /// demand, though the refresh worked.
  static let unaskedKey = "banksUnasked"
}

/// Where linked banks stand, for the Bank
/// screen and the overview: a refresh that
/// failed, and banks that want their
/// sign-in again.
struct BankStatus {
  /// The setup page, where banks are linked
  /// in Safari (`site/link.html`).
  static let setupPage = URL(
    string: """
      https://gastly92.github.io\
      /less-money/link.html
      """
  )

  private static let time:
    Date.FormatStyle = .dateTime
      .month().day().hour().minute()

  private static var preparing: String {
    String(localized: """
      Plaid is still getting the \
      transactions. Refresh again in a \
      minute.
      """)
  }

  private static var notAsked: String {
    String(localized: """
      Couldn't ask every bank for new \
      transactions. Showing what Plaid \
      already has.
      """)
  }

  /// Not asked, and still preparing.
  private static var both: String {
    String(localized: """
      Couldn't ask every bank for new \
      transactions, and Plaid is still \
      getting a new bank's. Refresh again \
      in a minute.
      """)
  }

  /// The names of linked accounts whose
  /// bank wants its sign-in again, A to Z.
  let signIn: [String]
  /// A bank wants its sign-in again.
  let needsSignIn: Bool
  private let result: SyncResult?
  /// A bank couldn't be asked for its
  /// newest transactions.
  private let unasked: Bool
  /// When the last refresh that worked
  /// ended, if one has.
  private let syncedAt: Date?

  /// From the stored banks and accounts,
  /// and the settings `SyncResult` names.
  init(
    banks: [Bank],
    accounts: [Account],
    result: String,
    syncedAt: Double = 0,
    unasked: Bool = false
  ) {
    self.unasked = unasked
    let stuck = Set(
      banks.filter(\.needsSignIn)
        .map(\.itemID)
    )
    signIn = accounts
      .filter {
        stuck.contains($0.bankID)
          && !$0.isClosed
      }
      .map(\.name)
      .sorted()
    needsSignIn = !stuck.isEmpty
    self.result = SyncResult(
      rawValue: result
    )
    self.syncedAt = syncedAt > 0
      ? Date(
        timeIntervalSinceReferenceDate:
          syncedAt
      )
      : nil
  }

  /// The backend's address from what was
  /// typed: https only, with a host.
  static func url(_ text: String) -> URL? {
    let trimmed = text.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    guard let url = URL(string: trimmed),
      url.scheme == "https",
      url.host() != nil
    else {
      return nil
    }
    return url
  }

  /// Whether `token` can be saved with
  /// the typed `address`.
  static func canSave(
    _ token: String,
    for address: String
  ) -> Bool {
    !token.isEmpty && url(address) != nil
  }

  /// What went wrong in the last refresh,
  /// or what it still waits on, if
  /// anything.
  var problem: String? {
    switch result {
    case .failed:
      String(localized: """
        Couldn't refresh. Showing what's \
        saved.
        """)
    case .refused:
      String(localized: """
        The backend didn't accept the \
        token. Save it again.
        """)
    case .preparing:
      unasked ? Self.both : Self.preparing
    case .done, .asked:
      unasked ? Self.notAsked : nil
    case nil:
      nil
    }
  }

  /// What a refresh still under way is
  /// doing.
  var note: String? {
    result == .asked
      ? String(localized: """
        Asked your banks for new \
        transactions. They can take a \
        minute to show.
        """)
      : nil
  }

  /// When the last refresh that worked
  /// ended.
  var lastRefresh: String? {
    syncedAt.map {
      let when = $0.formatted(Self.time)
      return String(
        localized: "Last refreshed \(when)"
      )
    }
  }

  /// What the overview flags: a bank that
  /// wants its sign-in, else a failed
  /// refresh.
  var alert: String? {
    needsSignIn
      ? String(localized: """
        A linked bank wants you to sign in \
        again.
        """)
      : problem
  }
}
