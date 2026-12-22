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

  let screen: ScreenID

  /// Where settings are kept.
  let defaults: UserDefaults
  /// Where the widget's feed goes.
  let writer: FeedWriter
  /// Refreshes linked banks.
  let refresher: Refresher

  init(
    screen: ScreenID,
    defaults: UserDefaults,
    writer: FeedWriter,
    refresher: Refresher
  ) {
    self.screen = screen
    self.defaults = defaults
    self.writer = writer
    self.refresher = refresher
  }

  var body: some View {
    switch screen {
    case .overview, .overviewEmpty,
      .overviewGaps, .overviewActivity,
      .overviewLinked:
      NavigationStack {
        OverviewView(
          defaults: defaults,
          writer: writer,
          refresher: refresher
        )
      }
    case .bank, .bankLinked, .bankProblems,
      .bankAsked:
      NavigationStack {
        BankView(refresher: refresher)
      }
    case .widget, .widgetOn,
      .widgetHidden, .widgetEmpty,
      .widgetUnsaved:
      NavigationStack {
        WidgetSettingsView(
          defaults: defaults,
          writer: writer
        )
      }
    case .transactions, .transactionsEmpty,
      .transactionsProblem,
      .transactionsRange:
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
