import SwiftData
import SwiftUI

/// A transaction's details: Plaid's category
/// for it, and how it counts toward the
/// Spending screen's totals, which the user
/// can choose. Plaid's category stays, so
/// Automatic undoes the choice. One that
/// couldn't be saved is put back, with a
/// warning and Try again.
struct EntryDetails: View {
  @Environment(\.modelContext)
  private var context
  /// What the list of choices shows.
  @State private var picked: Counted?
  @State private var unsaved: UnsavedChoice?
  private let entry: Entry

  /// `unsaved` is a choice that couldn't be
  /// saved, for pictures.
  init(
    entry: Entry,
    unsaved: UnsavedChoice?
  ) {
    self.entry = entry
    _picked = State(
      initialValue: entry.choice
    )
    _unsaved = State(initialValue: unsaved)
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
      if let unsaved {
        warning(unsaved)
      }
      choices
    }
    .onChange(of: picked) {
      if picked != entry.choice {
        save(picked)
      }
    }
  }

  private func warning(
    _ unsaved: UnsavedChoice
  ) -> some View {
    Section {
      Label(
        """
        Your choice couldn't be saved, so \
        this counts as it did before.
        """,
        systemImage:
          "exclamationmark.triangle"
      )
      .foregroundStyle(.orange)
      Button("Try again") {
        save(unsaved.choice)
      }
    }
  }

  /// Saves the choice, or shows the old
  /// one again with a warning.
  private func save(_ choice: Counted?) {
    unsaved = entry.count(as: choice) {
      try context.save()
    }
    picked = entry.choice
  }

  private var choices: some View {
    Section {
      Picker(
        "Count as",
        selection: $picked
      ) {
        Text("Automatic")
          .tag(nil as Counted?)
        ForEach(Counted.allCases) {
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
        category, or by whether money \
        came in or went out when that \
        doesn't say. Ignored leaves it \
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
