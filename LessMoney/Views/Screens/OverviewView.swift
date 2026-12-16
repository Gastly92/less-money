import SwiftData
import SwiftUI

/// Every account, grouped by kind, under
/// totals per currency, then the latest
/// transactions. With no accounts, it
/// offers the sample ones. A linked bank
/// that wants its sign-in, or a refresh
/// that failed, shows first.
struct OverviewView: View {
  @Environment(\.modelContext)
  private var context
  @Environment(\.now)
  private var now
  @Query(sort: \Account.name)
  private var accounts: [Account]
  @Query private var banks: [Bank]
  /// How the last refresh went.
  @AppStorage private var result: String
  /// Where settings are kept, for the
  /// widget's.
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
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: refresher.defaults
    )
  }

  var body: some View {
    let overview = Overview(
      accounts: accounts
    )
    let status = BankStatus(
      banks: banks,
      accounts: accounts,
      result: result
    )
    List {
      if let alert = status.alert {
        flag(alert)
      }
      ForEach(overview.totals) { total in
        totals(total)
      }
      if !overview.notes.isEmpty {
        notes(overview.notes)
      }
      ForEach(overview.groups) { group in
        Section(group.kind.title) {
          ForEach(group.accounts) {
            AccountRow(account: $0, now: now)
          }
        }
      }
      if !overview.recent.isEmpty {
        Section("Recent activity") {
          ForEach(overview.recent) {
            EntryRow(entry: $0)
          }
        }
      }
    }
    .overlay {
      if accounts.isEmpty {
        empty
      }
    }
    .navigationTitle("Overview")
    .toolbar {
      NavigationLink(destination: bank) {
        Label(
          "Bank",
          systemImage: "building.columns"
        )
      }
      NavigationLink(
        destination: WidgetSettingsView(
          defaults: defaults,
          writer: writer
        )
      ) {
        Label(
          "Widget",
          systemImage: "rectangle.3.group"
        )
      }
    }
  }

  /// A bank that wants its sign-in, or a
  /// failed refresh, opening the Bank
  /// screen.
  private func flag(
    _ alert: String
  ) -> some View {
    Section {
      NavigationLink(destination: bank) {
        Label(
          alert,
          systemImage:
            "exclamationmark.triangle"
        )
        .foregroundStyle(.orange)
      }
    }
  }

  /// What the totals leave out.
  private func notes(
    _ notes: [String]
  ) -> some View {
    Section {
      ForEach(notes, id: \.self) { note in
        Label(
          note,
          systemImage: "info.circle"
        )
        .font(.footnote)
      }
    }
  }

  /// Linking banks.
  private var bank: some View {
    BankView(refresher: refresher)
  }

  /// One currency's totals.
  private func totals(
    _ total: Overview.Total
  ) -> some View {
    Section {
      amount("Assets", total.assets, total)
      amount("Owed", total.owed, total)
      amount("Net", total.net, total)
    } header: {
      Text("Totals in \(total.currency)")
    }
  }

  private func amount(
    _ title: LocalizedStringKey,
    _ value: Decimal,
    _ total: Overview.Total
  ) -> some View {
    LabeledContent(title) {
      Text(
        value,
        format: .currency(
          code: total.currency
        )
      )
      .testID("amount")
    }
  }

  private var empty: some View {
    ContentUnavailableView {
      Label(
        "No accounts yet",
        systemImage: "building.columns"
      )
    } description: {
      Text("""
        Try the app with sample accounts. \
        They stay on this iPhone.
        """)
    } actions: {
      Button(
        "Show sample accounts",
        action: showSample
      )
      .buttonStyle(.borderedProminent)
    }
  }

  private func showSample() {
    SeedData.insert(into: context, now: now)
  }
}
