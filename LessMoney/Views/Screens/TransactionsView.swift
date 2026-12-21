import SwiftData
import SwiftUI

/// Every transaction, newest first, with
/// filters for one account and for a
/// recent period. A linked bank that wants
/// its sign-in, or a refresh that failed,
/// shows first, as on the overview.
struct TransactionsView: View {
  @Environment(\.now)
  private var now
  @Query private var entries: [Entry]
  @Query(sort: \Account.name)
  private var accounts: [Account]
  @Query private var banks: [Bank]
  /// How the last refresh went.
  @AppStorage private var result: String
  /// The account listed; nil for all.
  @State private var account: Account?
  @State private var period =
    Ledger.Period.all

  /// `defaults` hold how the last refresh
  /// went.
  init(defaults: UserDefaults) {
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: defaults
    )
  }

  var body: some View {
    let ledger = Ledger(
      entries: entries,
      account: account,
      period: period,
      now: now
    )
    let status = BankStatus(
      banks: banks,
      accounts: accounts,
      result: result
    )
    List {
      if let alert = status.alert {
        Label(
          alert,
          systemImage:
            "exclamationmark.triangle"
        )
        .foregroundStyle(.orange)
      }
      Section {
        filters
      }
      Section {
        if ledger.entries.isEmpty {
          Text(ledger.note)
            .foregroundStyle(.secondary)
        }
        ForEach(ledger.entries) {
          EntryRow(entry: $0)
        }
      }
    }
    .navigationTitle("Transactions")
  }

  @ViewBuilder
  private var filters: some View {
    Picker("Account", selection: $account) {
      Text("All accounts")
        .tag(nil as Account?)
      ForEach(accounts) { choice in
        Text(choice.name)
          .tag(choice as Account?)
      }
    }
    Picker("Period", selection: $period) {
      ForEach(Ledger.Period.allCases) {
        Text($0.title).tag($0)
      }
    }
  }
}
