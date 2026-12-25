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

  /// The setting with the last result.
  static let key = "syncResult"
  /// The setting with when the last
  /// refresh that worked ended (seconds
  /// since 2001; 0 for never).
  static let timeKey = "syncedAt"
  /// The setting with when the last
  /// refresh that got every bank up to
  /// date (`done`) ended, in the same
  /// form: what the widget's feed is
  /// dated after one that didn't.
  static let doneKey = "syncDoneAt"
  /// The setting that says a bank
  /// couldn't be asked for its newest
  /// transactions in the last refresh on
  /// demand, though the refresh worked.
  static let unaskedKey = "banksUnasked"
  /// The setting with when a bank last
  /// was asked for its newest
  /// transactions, in the same form as
  /// `timeKey`. Cleared when the token
  /// changes.
  static let askedKey = "banksAskedAt"

  /// The waits before the refreshes still
  /// due, `elapsed` seconds after a bank
  /// was asked: those of `rounds` (each a
  /// wait after the one before) not over
  /// yet, the first cut to what's left of
  /// it. None for a time before the
  /// asking (the clock was set back).
  static func waits(
    of rounds: [TimeInterval],
    since elapsed: TimeInterval
  ) -> [TimeInterval] {
    guard elapsed >= 0 else {
      return []
    }
    var end: TimeInterval = 0
    var due: [TimeInterval] = []
    for wait in rounds {
      end += wait
      if end > elapsed {
        due.append(min(wait, end - elapsed))
      }
    }
    return due
  }
}

/// Where a refresh on demand stands with
/// asking the banks for their newest
/// transactions, kept in settings while it
/// runs.
enum AskPhase: String {
  /// The banks are being asked.
  case asking
  /// A bank was asked: further refreshes
  /// follow while Plaid fetches.
  case asked
  /// The banks answered and none was
  /// newly asked, so nothing follows,
  /// but the first refresh is still
  /// going.
  case refreshing

  /// The setting with the phase; unset
  /// when no such refresh is under way.
  static let key = "bankAsk"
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
  private let phase: AskPhase?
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
    unasked: Bool = false,
    ask: String = ""
  ) {
    self.unasked = unasked
    phase = AskPhase(rawValue: ask)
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
    case .done:
      unasked ? Self.notAsked : nil
    case nil:
      nil
    }
  }

  /// What a refresh on demand still under
  /// way is doing.
  var note: String? {
    switch phase {
    case .asking:
      String(localized: """
        Asking your banks for new \
        transactions…
        """)
    case .asked:
      String(localized: """
        Asked your banks for new \
        transactions. They can take a \
        minute to show.
        """)
    case .refreshing:
      String(
        localized: "Refreshing transactions…"
      )
    case nil:
      nil
    }
  }

  /// Whether a refresh can be asked for:
  /// not while the banks are being asked.
  var canRefresh: Bool {
    phase != .asking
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
