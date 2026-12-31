import SwiftData
import SwiftUI

/// Every transaction, newest first, with
/// a search by name and filters for one
/// account, a recent period or a range of
/// days, how it counts, and a range of
/// amounts (`Ledger.Filter`). A tap opens
/// one (`EntryView`). A linked bank that
/// wants its sign-in, or a refresh that
/// failed, shows first, as on the
/// overview.
struct TransactionsView: View {
  @Environment(\.now)
  private var now
  @Query private var entries: [Entry]
  @Query(sort: \Account.name)
  private var accounts: [Account]
  /// Which ones are listed.
  @State private var filter: Ledger.Filter
  /// How the last refresh went.
  private let defaults: UserDefaults

  /// `defaults` hold how the last refresh
  /// went; `filter` is what's listed at
  /// first.
  init(
    defaults: UserDefaults,
    filter: Ledger.Filter
  ) {
    _filter = State(initialValue: filter)
    self.defaults = defaults
  }

  var body: some View {
    let ledger = Ledger(
      entries: entries,
      filter: filter,
      now: now
    )
    List {
      BankNotice(defaults: defaults)
      Section {
        Group {
          filters
        }
        .boxed("filters")
      }
      amounts
      Section {
        Group {
          rows(ledger)
        }
        .boxed("entries")
      }
    }
    .navigationTitle("Transactions")
    .navigationBarTitleDisplayMode(.inline)
    .refreshPulse(defaults)
    .navigationDestination(
      for: String.self
    ) {
      EntryView(id: $0)
    }
    .searchable(
      text: $filter.text,
      placement: .navigationBarDrawer(
        displayMode: .always
      ),
      prompt: "Name"
    )
    .scrollDismissesKeyboard(.interactively)
  }

  @ViewBuilder
  private func rows(
    _ ledger: Ledger
  ) -> some View {
    if ledger.entries.isEmpty {
      Text(ledger.note)
        .foregroundStyle(.secondary)
    }
    ForEach(ledger.entries) { entry in
      // By value: still open once a choice
      // takes it off the list.
      NavigationLink(
        value: entry.sourceID
      ) {
        EntryRow(entry: entry)
      }
      .testID("bankText")
    }
  }

  @ViewBuilder
  private var filters: some View {
    Picker(
      "Account",
      selection: $filter.account
    ) {
      Text("All accounts")
        .tag(nil as Account?)
      ForEach(accounts) { choice in
        Text(choice.name)
          .tag(choice as Account?)
      }
    }
    Picker(
      "Period",
      selection: $filter.period
    ) {
      ForEach(Ledger.Period.allCases) {
        Text($0.title).tag($0)
      }
    }
    if filter.period == .custom {
      DateRow("From", date: $filter.first)
        .testID("fromDate")
      DateRow("To", date: $filter.last)
    }
    Picker(
      "Counted as",
      selection: $filter.counted
    ) {
      Text("Anything")
        .tag(nil as Counted?)
      ForEach(Counted.allCases) {
        Text($0.title)
          .tag($0 as Counted?)
      }
    }
    if filter.flow != nil {
      flow
    }
  }

  /// Money in or out alone, as a total on
  /// the Spending screen opens; gone once
  /// it's cleared.
  private var flow: some View {
    Picker(
      "Direction",
      selection: $filter.flow
    ) {
      Text("In and out")
        .tag(nil as Ledger.Flow?)
      ForEach(Ledger.Flow.allCases) {
        Text($0.title)
          .tag($0 as Ledger.Flow?)
      }
    }
  }

  /// The limits on the amount, and how
  /// they count.
  private var amounts: some View {
    Section {
      Group {
        amount("At least", $filter.least)
        amount("At most", $filter.most)
      }
      .boxed("amounts")
    } header: {
      Text("Amount")
    } footer: {
      Text("""
        By size, whether money in or out, \
        in each transaction's own \
        currency. Nothing is converted.
        """)
    }
  }

  /// A limit on the amount, typed.
  private func amount(
    _ title: LocalizedStringKey,
    _ text: Binding<String>
  ) -> some View {
    LabeledContent(title) {
      TextField("Any", text: text)
        .keyboardType(.decimalPad)
        .multilineTextAlignment(.trailing)
    }
  }
}

extension View {
  /// Opens a `Ledger.Filter` a link holds
  /// as its transactions. By value, as
  /// their rows open: a list pushed any
  /// other way loses its place when a row
  /// in it is.
  func opensLedger(
    _ defaults: UserDefaults
  ) -> some View {
    navigationDestination(
      for: Ledger.Filter.self
    ) {
      TransactionsView(
        defaults: defaults, filter: $0
      )
    }
  }
}
