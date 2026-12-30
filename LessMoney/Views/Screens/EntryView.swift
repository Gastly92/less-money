import SwiftData
import SwiftUI

/// One transaction (`EntryDetails`), found
/// by its source's ID each time it draws: a
/// refresh may delete it while it's open,
/// as when a pending one posts, and a
/// deleted one can't be read.
struct EntryView: View {
  @Query private var found: [Entry]

  init(id: String) {
    _found = Query(
      filter: #Predicate {
        $0.sourceID == id
      }
    )
  }

  var body: some View {
    content
      .navigationTitle("Transaction")
      .navigationBarTitleDisplayMode(
        .inline
      )
  }

  @ViewBuilder
  private var content: some View {
    if let entry = found.first {
      EntryDetails(entry: entry)
    } else {
      ContentUnavailableView(
        "No longer here",
        systemImage: "questionmark.circle",
        description: Text("""
          Your bank removed or replaced \
          this transaction. If it was \
          pending, look for the posted one \
          in Transactions.
          """)
      )
    }
  }
}
