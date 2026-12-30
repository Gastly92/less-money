import SwiftData
import SwiftUI

/// A transaction's details: Plaid's category
/// for it, and how it counts toward the
/// Spending screen's totals, which the user
/// can choose. Plaid's category stays, so
/// Automatic undoes the choice.
struct EntryDetails: View {
  @Environment(\.modelContext)
  private var context
  @Bindable private var entry: Entry

  init(entry: Entry) {
    self.entry = entry
  }

  var body: some View {
    List {
      EntryRow(entry: entry)
      Section {
        LabeledContent("Plaid's category") {
          category
        }
        LabeledContent("Automatic") {
          Text(entry.automatic.title)
        }
      }
      choices
    }
    .onChange(of: entry.countAsRaw) {
      try? context.save()
    }
  }

  private var choices: some View {
    Section {
      Picker(
        "Count as",
        selection: $entry.choice
      ) {
        Text("Automatic")
          .tag(nil as Counted?)
        ForEach(Counted.choices) {
          Text($0.title)
            .tag($0 as Counted?)
        }
      }
      .pickerStyle(.inline)
      .labelsHidden()
    } header: {
      Text("Count as")
    } footer: {
      Text("""
        Automatic goes by Plaid's \
        category, which your choice \
        never changes. Ignored leaves it \
        out of the Spending totals.
        """)
    }
  }

  @ViewBuilder
  private var category: some View {
    let names = entry.categoryNames
    if names.isEmpty {
      Text("None")
    }
    VStack(alignment: .trailing) {
      ForEach(names, id: \.self) {
        Text($0)
          .testID("bankText")
      }
    }
  }
}
