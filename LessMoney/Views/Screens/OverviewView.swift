import SwiftData
import SwiftUI

/// A summary of the accounts: a row for
/// each kind with its sum, which a tap
/// opens to its accounts, and Net cash
/// (`Overview`). Then the latest
/// transactions and a way to all of them
/// (`TransactionsView`). With no accounts,
/// it points to the Bank screen. A linked
/// bank that wants its sign-in, or a refresh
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
  /// The kinds whose accounts show.
  @State private var open: Set<AccountKind>
  /// Where settings are kept, for the
  /// widget's.
  private let defaults: UserDefaults
  private let writer: FeedWriter
  private let refresher: Refresher

  init(
    defaults: UserDefaults,
    writer: FeedWriter,
    refresher: Refresher,
    open: Set<AccountKind>
  ) {
    self.defaults = defaults
    self.writer = writer
    self.refresher = refresher
    _open = State(initialValue: open)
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
      accounts: accounts, now: now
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
      ForEach(overview.blocks) { block in
        summary(block)
      }
      if !overview.notes.isEmpty {
        notes(overview.notes)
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

  /// What the sums leave out.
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

  /// A block's kinds, and Net cash under
  /// checking and credit cards with how
  /// it's worked out.
  private func summary(
    _ block: Overview.Block
  ) -> some View {
    Section {
      ForEach(block.groups) { group in
        rows(group)
      }
      if let net = block.netCash {
        SumRow(
          Text("Net cash"),
          sums: net,
          isStale: block.isStale,
          chevron: .hidden
        )
      }
    } footer: {
      if block.netCash != nil {
        Text("""
          Net cash is checking minus \
          what's owed on credit cards.
          """)
      }
    }
  }

  /// A kind's sum, which a tap opens to
  /// its accounts and closes again.
  @ViewBuilder
  private func rows(
    _ group: Overview.Group
  ) -> some View {
    let kind = group.kind
    let isOpen = open.contains(kind)
    Button {
      open.formSymmetricDifference([kind])
    } label: {
      SumRow(
        Text(kind.title),
        sums: group.sums,
        isStale: group.isStale,
        chevron: isOpen ? .open : .closed
      )
    }
    .tint(Color.primary)
    .accessibilityValue(
      isOpen ? Text("Expanded")
        : Text("Collapsed")
    )
    .testID(kind.rawValue)
    if isOpen {
      ForEach(group.accounts) {
        AccountRow(account: $0, now: now)
      }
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
