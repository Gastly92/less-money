import SwiftData
import SwiftUI

/// A summary of the accounts: a row for
/// each kind with its sum, which a tap
/// opens to its accounts, and Net cash
/// under checking and credit cards
/// (`Overview`). Then the latest
/// transactions and a way to all of them
/// (`TransactionsView`). With no accounts,
/// it points to the Bank screen. A linked
/// bank that wants its sign-in, or a token
/// that wasn't accepted, shows first; how
/// the last refresh went is under the title
/// (`statusTitle`). Pulling down asks the
/// banks for their newest transactions, and
/// lets go at once.
struct OverviewView: View {
  @Environment(\.now)
  private var now
  @Environment(\.modelContext)
  private var context
  @Environment(\.scenePhase)
  private var scene
  @Environment(\.accessibilityReduceMotion)
  private var reducesMotion
  @Query(sort: \Account.name)
  private var accounts: [Account]
  @Query private var banks: [Bank]
  /// How the last refresh went.
  @AppStorage private var result: String
  /// Where a refresh stands.
  @AppStorage private var phase: String
  /// The kinds whose accounts show.
  @State private var open: Set<AccountKind>
  /// The glint has run across Net cash, as
  /// it does each time the app opens.
  @State private var isSwept = false
  private let refresher: Refresher

  init(
    refresher: Refresher,
    open: Set<AccountKind>
  ) {
    self.refresher = refresher
    _open = State(initialValue: open)
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: refresher.defaults
    )
    _phase = AppStorage(
      wrappedValue: "",
      AskPhase.key,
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
      phase: phase
    )
    List {
      if let alert = status.alert {
        flag(alert)
      }
      if !overview.isEmpty {
        summary(overview)
      }
      if !overview.notes.isEmpty {
        notes(overview.notes)
      }
      if !overview.recent.isEmpty {
        recent(overview.recent)
      }
    }
    // A pull made the bar flash at the
    // edge.
    .scrollIndicators(.hidden)
    .refreshable {
      refresher.pulled(
        in: context, now: now
      )
    }
    .overlay {
      if accounts.isEmpty {
        empty
      }
    }
    .statusTitle(
      "Overview", refresher.defaults
    )
    .onChange(of: scene, initial: true) {
      sweep()
    }
    .opensLedger(refresher.defaults)
  }

  /// Runs the glint as the app opens, and
  /// takes it back as it closes.
  private func sweep() {
    withAnimation(
      reducesMotion
        ? nil : .easeOut(duration: 1.1)
    ) {
      isSwept = scene == .active
        || isSwept && scene != .background
    }
  }

  /// The latest transactions, and a way
  /// to all of them.
  private func recent(
    _ entries: [Entry]
  ) -> some View {
    Section("Recent activity") {
      ForEach(entries) {
        EntryRow(entry: $0)
      }
      NavigationLink(
        "All transactions",
        value: Ledger.Filter(now: now)
      )
    }
  }

  /// A bank that wants its sign-in, or a
  /// token that wasn't accepted, opening
  /// the Bank screen.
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

  /// Every kind, with Net cash under the
  /// two it comes from.
  private func summary(
    _ overview: Overview
  ) -> some View {
    Section {
      ForEach(overview.cash) { group in
        rows(group)
      }
      if let net = overview.netCash {
        SumRow(
          Text("Net cash"),
          sums: net,
          isStale: overview.isCashStale,
          chevron: .hidden,
          // Orange is lost on metal.
          mark: overview.mood?.ink ?? .orange
        )
        .metal(
          overview.mood, isSwept: isSwept
        )
      }
      ForEach(overview.others) { group in
        rows(group)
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
