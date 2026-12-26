import SwiftData
import SwiftUI

/// Every account, grouped by kind, under
/// totals per currency, then the latest
/// transactions and a way to all of them
/// (`TransactionsView`). With no accounts,
/// it
/// points to the Bank screen. A linked bank
/// that wants its sign-in, or a refresh
/// that failed or couldn't ask every
/// bank, shows first, under what
/// a refresh still under way is doing.
/// Pulling down asks the banks for
/// their newest transactions.
struct OverviewView: View {
  @Environment(\.now)
  private var now
  @Environment(\.modelContext)
  private var context
  @Query(sort: \Account.name)
  private var accounts: [Account]
  @Query private var banks: [Bank]
  /// How the last refresh went.
  @AppStorage private var result: String
  /// Where asking the banks stands.
  @AppStorage private var ask: String
  /// A bank couldn't be asked for its
  /// newest transactions.
  @AppStorage private var unasked: Bool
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
    _ask = AppStorage(
      wrappedValue: "",
      AskPhase.key,
      store: refresher.defaults
    )
    _unasked = AppStorage(
      wrappedValue: false,
      SyncResult.unaskedKey,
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
      result: result,
      unasked: unasked,
      ask: ask
    )
    List {
      notices(status)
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
          NavigationLink(
            "All transactions",
            destination: TransactionsView(
              defaults: refresher.defaults,
              filter: Ledger.Filter(now: now)
            )
          )
        }
      }
    }
    .refreshable {
      await refresher.pulled(
        in: context, now: now
      )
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

  /// What comes first: a refresh under
  /// way, then what needs attention.
  @ViewBuilder
  private func notices(
    _ status: BankStatus
  ) -> some View {
    if let note = status.note {
      progress(note)
    }
    if let alert = status.alert {
      flag(alert)
    }
  }

  /// What a refresh under way is doing,
  /// so the app isn't left before it
  /// ends.
  private func progress(
    _ note: String
  ) -> some View {
    Section {
      Label(
        note,
        systemImage:
          "arrow.triangle.2.circlepath"
      )
      .foregroundStyle(.secondary)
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

  /// No accounts: how to link a bank.
  private var empty: some View {
    ContentUnavailableView {
      Label(
        "No accounts yet",
        systemImage: "building.columns"
      )
    } description: {
      Text("""
        Open Bank to save your token and \
        link a bank on the setup page. Its \
        accounts show here.
        """)
    } actions: {
      NavigationLink(
        "Open Bank",
        destination: bank
      )
      .buttonStyle(.borderedProminent)
      .testID("openBank")
    }
  }
}
