import Foundation
import ScreenJumps

/// UI tests jump between the screens
/// within one launch (`ScreenHost`'s
/// `screenJumps`).
extension ScreenID: Jumpable {}

/// What each screen state needs before it's
/// shown, for UI and snapshot tests.
extension ScreenID {
  /// The Sandbox banks the screen shows
  /// (`SeedData`), or nil for an empty app.
  /// Each state fits on one phone screen:
  /// a list draws only the rows in view.
  /// `main`'s ends above the tab bar: its
  /// glass blurs text under it a little
  /// differently each time.
  var sample: SeedData.Sample? {
    switch self {
    case .spending, .entry, .entryChanged,
      .entryUnplaced, .entryUnsaved,
      .spendingPreparing, .spendingAsking,
      .transactionsCounted:
      .months
    case .spendingCurrencies:
      .currencies
    case .recurring, .recurringAsking:
      .repeating
    case .recurringLate:
      .late
    case .overview, .overviewOpen,
      .transactions, .transactionsRange,
      .transactionsAsking:
      .everyKind
    case .overviewGaps, .overviewStale:
      .gaps
    case .accounts, .accountsUnsaved,
      .widgetNamed:
      .named
    case .main, .overviewActivity, .widget,
      .widgetOn, .widgetHidden,
      .widgetUnsaved:
      .card
    case .overviewLinked, .bankProblems,
      .transactionsProblem,
      .spendingSignIn:
      .signIn
    case .bankLinked, .bankAsking,
      .overviewAsking, .overviewUnasked:
      .linked
    case .overviewEmpty, .widgetEmpty,
      .spendingEmpty, .spendingFailed,
      .entryGone, .recurringEmpty,
      .storeError, .bank, .settings,
      .transactionsEmpty, .accountsEmpty:
      nil
    }
  }

  /// The kinds the overview starts with
  /// opened to their accounts: all of
  /// them where the accounts are what the
  /// screen is for, none anywhere else.
  var opened: Set<AccountKind> {
    let open: [Self] = [
      .overviewOpen, .overviewGaps,
    ]
    return open.contains(self)
      ? Set(AccountKind.allCases) : []
  }

  /// What the Transactions screen lists
  /// at first: everything, or for
  /// `transactionsRange` yesterday and
  /// today's of 10 or more, or for
  /// `transactionsCounted` spending.
  func filter(now: Date) -> Ledger.Filter {
    var made = Ledger.Filter(now: now)
    if self == .transactionsRange {
      made.period = .custom
      made.first = now - 86_400
      made.least = "10"
    }
    if self == .transactionsCounted {
      made.counted = .spending
    }
    return made
  }

  /// The transaction a screen about one
  /// shows, by its source's ID.
  var pickedEntry: String {
    switch self {
    case .entryChanged:
      SeedData.changed
    case .entryUnplaced:
      SeedData.credit
    default:
      "market"
    }
  }

  /// The choice `entryUnsaved` couldn't
  /// save.
  var unsaved: UnsavedChoice? {
    self == .entryUnsaved
      ? UnsavedChoice(choice: .ignored)
      : nil
  }

  /// The account whose nickname
  /// `accountsUnsaved` couldn't save, by
  /// its source's ID: checking.
  var unsavedAccount: String? {
    self == .accountsUnsaved ? "chk" : nil
  }

  /// Whether the backend's address and the
  /// app token are set.
  var isLinked: Bool {
    let linked: [Self] = [
      .overviewLinked, .overviewAsking,
      .overviewUnasked,
      .bankLinked, .bankProblems,
      .bankAsking, .transactionsProblem,
      .spendingPreparing, .spendingSignIn,
      .spendingFailed, .recurringLate,
      .spendingAsking, .recurringAsking,
      .transactionsAsking,
    ]
    return linked.contains(self)
  }

  /// The saved token record linked screens
  /// start with (`Pairing`), kept in
  /// memory, never the Keychain.
  var savedToken: String? {
    isLinked
      ? "https://lessmoney.example\nui-test"
      : nil
  }

  /// The feed file in UI tests, if not
  /// their own: none for `widgetUnsaved`,
  /// so saving keeps failing there.
  var feedFile: FeedFile? {
    self == .widgetUnsaved
      ? FeedFile(url: nil) : nil
  }

  /// How a linked screen's last refresh
  /// went.
  private var result: SyncResult {
    switch self {
    case .bankAsking, .overviewAsking,
      .bankLinked, .overviewUnasked,
      .spendingAsking, .recurringAsking,
      .transactionsAsking:
      .done
    case .spendingPreparing:
      .preparing
    default:
      .failed
    }
  }

  /// Sets `defaults` up for this screen:
  /// the widget on for every widget screen
  /// but `widget`, hiding details for
  /// `widgetHidden` and `widgetUnsaved`,
  /// and the unapplied change for
  /// `widgetUnsaved`. Linked screens get
  /// the backend's address and their last
  /// refresh, an hour before `now`.
  func prepare(
    _ defaults: UserDefaults,
    now: Date
  ) {
    let shown: [Self] = [
      .widgetOn, .widgetHidden, .widgetEmpty,
      .widgetUnsaved, .widgetNamed,
    ]
    let hidden: [Self] = [
      .widgetHidden, .widgetUnsaved,
    ]
    defaults.set(
      shown.contains(self),
      forKey: WidgetFeed.onKey
    )
    defaults.set(
      hidden.contains(self),
      forKey: WidgetFeed.hidesKey
    )
    defaults.set(
      self == .widgetUnsaved,
      forKey: WidgetFeed.unsavedKey
    )
    guard isLinked else {
      return
    }
    let asking: [Self] = [
      .bankAsking, .overviewAsking,
      .spendingAsking, .recurringAsking,
      .transactionsAsking,
    ]
    defaults.set(
      self == .overviewUnasked,
      forKey: SyncResult.unaskedKey
    )
    if asking.contains(self) {
      defaults.set(
        AskPhase.asking.rawValue,
        forKey: AskPhase.key
      )
    }
    defaults.set(
      result.rawValue,
      forKey: SyncResult.key
    )
    defaults.set(
      now.timeIntervalSinceReferenceDate
        - 3600,
      forKey: SyncResult.timeKey
    )
  }
}
