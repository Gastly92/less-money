import SwiftData
import SwiftUI

/// Every account, grouped by kind, under
/// totals per currency, then the latest
/// transactions. With no accounts, it
/// offers the sample ones.
struct OverviewView: View {
  @Environment(\.modelContext)
  private var context
  @Environment(\.now)
  private var now
  @Query(sort: \Account.name)
  private var accounts: [Account]
  /// Where settings are kept, for the
  /// widget's.
  private let defaults: UserDefaults
  private let writer: FeedWriter

  init(
    defaults: UserDefaults,
    writer: FeedWriter
  ) {
    self.defaults = defaults
    self.writer = writer
  }

  var body: some View {
    let overview = Overview(
      accounts: accounts
    )
    List {
      ForEach(overview.totals) { total in
        totals(total)
      }
      if !overview.notes.isEmpty {
        Section {
          ForEach(
            overview.notes, id: \.self
          ) { note in
            Label(
              note,
              systemImage: "info.circle"
            )
            .font(.footnote)
          }
        }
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
