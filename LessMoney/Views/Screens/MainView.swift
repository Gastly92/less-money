import SwiftData
import SwiftUI

/// The app's main screens as tabs:
/// Overview, Spending, Recurring,
/// Transactions and Settings.
struct MainView: View {
  @Environment(\.now)
  private var now
  private let defaults: UserDefaults
  private let writer: FeedWriter
  private let refresher: Refresher

  init(
    defaults: UserDefaults,
    writer: FeedWriter,
    refresher: Refresher
  ) {
    self.defaults = defaults
    self.writer = writer
    self.refresher = refresher
  }

  var body: some View {
    TabView {
      overview
      spending
      recurring
      transactions
      settings
    }
  }

  private var overview: some View {
    NavigationStack {
      OverviewView(
        refresher: refresher, open: []
      )
    }
    .tabItem {
      Label(
        "Overview", systemImage: "house"
      )
    }
  }

  private var spending: some View {
    NavigationStack {
      SpendingView(
        defaults: refresher.defaults
      )
    }
    .tabItem {
      Label(
        "Spending", systemImage: "chart.bar"
      )
    }
  }

  private var recurring: some View {
    NavigationStack {
      RecurringView(
        defaults: refresher.defaults
      )
    }
    .tabItem {
      Label(
        "Recurring", systemImage: "repeat"
      )
    }
  }

  private var transactions: some View {
    NavigationStack {
      TransactionsView(
        defaults: refresher.defaults,
        filter: Ledger.Filter(now: now)
      )
    }
    .tabItem {
      Label(
        "Transactions",
        systemImage: "list.bullet"
      )
    }
  }

  private var settings: some View {
    NavigationStack {
      SettingsView(
        defaults: defaults,
        writer: writer,
        refresher: refresher
      )
    }
    .tabItem {
      Label(
        "Settings", systemImage: "gearshape"
      )
    }
  }
}
