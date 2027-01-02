import ScreenJumps
import SwiftData
import SwiftUI

/// Shows one screen (`ScreenID`): where the
/// app starts, and each screen state UI and
/// snapshot tests open directly.
struct ScreenHost: View {
  /// What the store-error screen shows in
  /// snapshots (UI tests open it through
  /// the real failure, in `AppLaunch`).
  private static let error =
    CocoaError(.fileWriteOutOfSpace)
      .localizedDescription

  @Environment(\.now)
  private var now

  @Environment(\.modelContext)
  private var context

  @State private var screen: ScreenID

  /// Where settings are kept.
  let defaults: UserDefaults
  /// Where the widget's feed goes. A jump
  /// swaps in the new screen's own, and
  /// its refresher.
  @State private var writer: FeedWriter
  /// Refreshes linked banks.
  @State private var refresher: Refresher
  /// The app's: keeps the widget's feed
  /// and the banks up to date behind the
  /// screen (`FeedSync`, `BankSync`).
  /// Snapshots draw without.
  let syncs: Bool
  /// For UI tests: hidden buttons, one a
  /// screen, that show it afresh without
  /// relaunching the app (`screenJumps`,
  /// from the template's package).
  let jumpable: Bool

  init(
    screen: ScreenID,
    defaults: UserDefaults,
    writer: FeedWriter,
    refresher: Refresher,
    syncs: Bool,
    jumpable: Bool
  ) {
    _screen = State(initialValue: screen)
    self.defaults = defaults
    _writer = State(initialValue: writer)
    _refresher = State(
      initialValue: refresher
    )
    self.syncs = syncs
    self.jumpable = jumpable
  }

  var body: some View {
    page
      .background {
        if syncs {
          FeedSync(
            writer: writer,
            defaults: defaults
          )
          BankSync(refresher: refresher)
        }
      }
      .screenJumps(
        jumpable,
        screen: $screen
      ) { target in
        guard
          let fresh = try? AppLaunch.jump(
            context,
            defaults: defaults,
            for: target
          )
        else { return }
        (writer, refresher) = fresh
      }
  }

  @ViewBuilder
  private var page: some View {
    switch screen {
    case .main:
      MainView(
        defaults: defaults,
        writer: writer,
        refresher: refresher
      )
    case .spending, .spendingEmpty,
      .spendingCurrencies,
      .spendingPreparing,
      .spendingSignIn, .spendingFailed,
      .spendingAsking:
      NavigationStack {
        SpendingView(
          defaults: refresher.defaults
        )
      }
    case .recurring, .recurringLate,
      .recurringEmpty, .recurringAsking:
      NavigationStack {
        RecurringView(
          defaults: refresher.defaults
        )
      }
    case .entry, .entryChanged,
      .entryUnplaced, .entryUnsaved,
      .entryGone:
      NavigationStack {
        EntryView(
          id: screen.pickedEntry,
          unsaved: screen.unsaved
        )
      }
    case .overview, .overviewEmpty,
      .overviewOpen, .overviewGaps,
      .overviewStale, .overviewActivity,
      .overviewLinked, .overviewAsking,
      .overviewUnasked:
      NavigationStack {
        OverviewView(
          refresher: refresher,
          open: screen.opened
        )
      }
    case .settings:
      NavigationStack {
        SettingsView(
          defaults: defaults,
          writer: writer,
          refresher: refresher
        )
      }
    case .bank, .bankLinked, .bankProblems,
      .bankAsking:
      NavigationStack {
        BankView(refresher: refresher)
      }
    case .accounts, .accountsEmpty,
      .accountsUnsaved:
      NavigationStack {
        AccountsView(
          isUnsaved:
            screen == .accountsUnsaved
        )
      }
    case .widget, .widgetOn,
      .widgetHidden, .widgetEmpty,
      .widgetUnsaved, .widgetNamed:
      NavigationStack {
        WidgetSettingsView(
          defaults: defaults,
          writer: writer
        )
      }
    case .transactions, .transactionsEmpty,
      .transactionsProblem,
      .transactionsRange,
      .transactionsCounted,
      .transactionsAsking:
      NavigationStack {
        TransactionsView(
          defaults: refresher.defaults,
          filter: screen.filter(now: now)
        )
      }
    case .storeError:
      StoreErrorView(details: Self.error)
    }
  }
}
