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
  /// How the last refresh went.
  private let defaults: UserDefaults

  init(defaults: UserDefaults) {
    self.defaults = defaults
    _span = State(initialValue: .month)
    _chosen = State(initialValue: 0)
  }

  var body: some View {
    let spending = Spending(
      entries: entries, span: span, now: now
    )
    List {
      BankNotice(defaults: defaults)
      if !entries.isEmpty {
        Section {
          Group {
            spans
            strips(spending)
          }
          .boxed("bars")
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
    .navigationBarTitleDisplayMode(.inline)
    .refreshPulse(defaults)
    .opensLedger(defaults)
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
      Group {
        placed(period)
      }
      .boxed("totals")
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

  @ViewBuilder
  private func placed(
    _ period: Spending.Period
  ) -> some View {
    row(
      "Income",
      period.tally.income,
      opens: Ledger.Filter(period, .income)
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
        Group {
          unplaced(
            "Money in",
            tally.unplacedIn,
            period,
            .moneyIn
          )
          unplaced(
            "Money out",
            tally.unplacedOut,
            period,
            .moneyOut
          )
        }
        .boxed("unplaced")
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

  /// One way's row, if there's any.
  @ViewBuilder
  private func unplaced(
    _ title: LocalizedStringKey,
    _ sums: [Overview.Sum],
    _ period: Spending.Period,
    _ flow: Ledger.Flow
  ) -> some View {
    if !sums.isEmpty {
      row(
        title,
        sums,
        opens: Ledger.Filter(
          period, .unclassified, flow
        )
      )
    }
  }

  /// A total, which a tap opens to its
  /// transactions.
  private func row(
    _ title: LocalizedStringKey,
    _ sums: [Overview.Sum],
    opens list: Ledger.Filter
  ) -> some View {
    NavigationLink(value: list) {
      SumRow(
        Text(title),
        sums: sums,
        isStale: false,
        chevron: .link
      )
    }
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
