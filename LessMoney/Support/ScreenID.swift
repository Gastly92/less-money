/// Every screen (and screen state) in the
/// app. UI tests open each one directly with
/// `-uiTesting -showScreen <rawValue>` and
/// run the localization check on all of
/// them; snapshot tests show each one
/// (some not in light: `SnapshotTests`).
/// `ScreenHost` shows each case.
///
/// Also compiled into the UI test target
/// (see `project.yml`), so the tests always
/// loop over the full list. Adding a screen:
/// add a case here and show it in
/// `ScreenHost`; CI (`check-screens.sh`)
/// fails if a view in `Views/Screens/` isn't
/// shown there. `Sendable` is declared
/// here, in its own file, as Swift needs
/// for screen jumps (`Jumpable`, in
/// `ScreenState.swift`).
enum ScreenID: String, CaseIterable,
  Sendable {
  /// Where the app starts: the main
  /// screens as tabs.
  case main
  /// The overview: each kind of account
  /// as one row, with none, with every
  /// kind opened to its accounts, opened
  /// on an account out of date and one
  /// with no balance, and those two with
  /// their kinds closed.
  case overview, overviewEmpty, overviewOpen
  case overviewGaps, overviewStale
  case overviewActivity
  /// A linked bank that wants its sign-in
  /// again, and a refresh that failed.
  case overviewLinked
  /// The banks being asked for their
  /// newest transactions.
  case overviewAsking
  /// The same on the other lists: said
  /// under their titles.
  case spendingAsking, recurringAsking
  case transactionsAsking
  /// A refresh that worked, though a
  /// bank couldn't be asked for its
  /// newest transactions.
  case overviewUnasked
  /// The way to Bank, Accounts and
  /// Widget.
  case settings
  /// The accounts and their nicknames:
  /// one nicknamed, none linked, and a
  /// nickname that couldn't be saved.
  case accounts, accountsEmpty
  case accountsUnsaved
  /// Linking banks: nothing set yet, a
  /// bank linked and refreshed, a bank
  /// that wants its sign-in after a failed
  /// refresh, and the banks being asked
  /// for their newest transactions.
  case bank, bankLinked, bankProblems
  case bankAsking
  /// The widget's settings: off, on, with
  /// details hidden, on with no
  /// transactions, and a change not
  /// applied.
  case widget, widgetOn, widgetHidden
  case widgetEmpty
  /// Details hidden, but the widget
  /// couldn't be updated.
  case widgetUnsaved
  /// On, with a nicknamed account.
  case widgetNamed
  /// Every transaction: some, none,
  /// under a bank that wants its sign-in,
  /// and kept to a range of days and
  /// amounts.
  case transactions, transactionsEmpty
  case transactionsProblem
  case transactionsRange
  /// Only what counts as spending.
  case transactionsCounted
  /// One transaction, counted by Plaid's
  /// category and by the user's choice, one
  /// with no category, and one deleted
  /// meanwhile.
  case entry, entryChanged
  case entryUnplaced, entryGone
  /// A choice that couldn't be saved.
  case entryUnsaved
  /// Income and spending by month: in one
  /// currency, in two, and with none.
  case spending, spendingCurrencies
  case spendingEmpty
  /// Banks' transactions may be missing:
  /// one still being fetched, one that
  /// wants its sign-in, and a failed
  /// refresh with nothing here yet.
  case spendingPreparing, spendingSignIn
  case spendingFailed
  /// What repeats and is coming: with one
  /// that stopped, with one late after a
  /// failed refresh, and with none.
  case recurring, recurringLate
  case recurringEmpty
  case storeError
}
