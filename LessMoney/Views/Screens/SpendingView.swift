import SwiftData
import SwiftUI

/// Money in and out by week, month, quarter
/// or year (`Spending`): bars for the
/// latest periods, and the chosen one's
/// income, total spend and difference, with
/// a warning first when a bank's
/// transactions may be missing. What
/// Plaid's categories don't place shows
/// apart. A tap on a total lists its
/// transactions.
struct SpendingView: View {
  @Environment(\.now)
  private var now
  @Query private var entries: [Entry]
  @State private var span: Spending.Span
  /// How many periods back shows.
  @State private var chosen: Int
  /// The transactions a tap asked for.
  @State private var shown: Ledger.Filter?
  /// How the last refresh went.
  private let defaults: UserDefaults

  init(defaults: UserDefaults) {
    self.defaults = defaults
    _span = State(initialValue: .month)
    _chosen = State(initialValue: 0)
    _shown = State(initialValue: nil)
  }

  var body: some View {
    let spending = Spending(
      entries: entries, span: span, now: now
    )
    List {
      BankNotice(defaults: defaults)
      if !entries.isEmpty {
        Section {
          spans
          strips(spending)
        }
        totals(spending.periods[chosen])
      }
    }
    .overlay {
      if entries.isEmpty {
        empty
      }
    }
    .navigationTitle("Spending")
    .refreshNote(defaults)
    .navigationDestination(item: $shown) {
      TransactionsView(
        defaults: defaults, filter: $0
      )
    }
  }

  private var spans: some View {
    Picker("Period", selection: $span) {
      ForEach(Spending.Span.allCases) {
        Text($0.title).tag($0)
      }
    }
    .pickerStyle(.segmented)
    .onChange(of: span) {
      chosen = 0
    }
  }

  /// The bars, for each currency.
  private func strips(
    _ spending: Spending
  ) -> some View {
    ForEach(
      spending.currencies, id: \.self
    ) { code in
      VStack(alignment: .leading) {
        if spending.currencies.count > 1 {
          Text(code)
            .font(.headline)
            .testID("amount")
        }
        PeriodStrip(
          bars: spending.bars(code),
          currency: code,
          chosen: $chosen
        )
      }
    }
  }

  @ViewBuilder
  private func totals(
    _ period: Spending.Period
  ) -> some View {
    Section {
      row(
        "Income",
        period.tally.income,
        opens: Ledger.Filter(
          period, .income
        )
      )
      row(
        "Total spend",
        period.tally.spent,
        opens: Ledger.Filter(
          period, .spending
        )
      )
      SumRow(
        Text("Difference"),
        sums: period.tally.difference,
        isStale: false,
        chevron: .hidden
      )
    } header: {
      Text(period.name)
        .textCase(nil)
        .testID("date")
    } footer: {
      VStack(alignment: .leading) {
        ForEach(period.notes, id: \.self) {
          Text($0)
        }
      }
    }
    unplaced(period)
  }

  /// What's in no total, as Plaid's
  /// category doesn't say what it is.
  @ViewBuilder
  private func unplaced(
    _ period: Spending.Period
  ) -> some View {
    let tally = period.tally
    let money = tally.unplacedIn
      + tally.unplacedOut
    if !money.isEmpty {
      Section {
        if !tally.unplacedIn.isEmpty {
          row(
            "Money in",
            tally.unplacedIn,
            opens: Ledger.Filter(
              period,
              .unclassified,
              .moneyIn
            )
          )
        }
        if !tally.unplacedOut.isEmpty {
          row(
            "Money out",
            tally.unplacedOut,
            opens: Ledger.Filter(
              period,
              .unclassified,
              .moneyOut
            )
          )
        }
      } header: {
        Text("Unclassified")
      } footer: {
        Text("""
          Not in the totals above. Open a \
          transaction to choose how it \
          counts.
          """)
      }
    }
  }

  /// A total, which a tap opens to its
  /// transactions.
  private func row(
    _ title: LocalizedStringKey,
    _ sums: [Overview.Sum],
    opens list: Ledger.Filter
  ) -> some View {
    Button {
      shown = list
    } label: {
      SumRow(
        Text(title),
        sums: sums,
        isStale: false,
        chevron: .closed
      )
    }
    .tint(Color.primary)
  }

  private var empty: some View {
    ContentUnavailableView {
      Label(
        "No spending yet",
        systemImage: "chart.bar"
      )
    } description: {
      Text("""
        Money in and out shows here once \
        a linked bank's transactions \
        arrive. Link banks from the \
        overview.
        """)
    }
  }
}
