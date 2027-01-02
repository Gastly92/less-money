import SwiftUI

/// One transaction: who, when, on which
/// account, whether it's still pending, how
/// the user chose to count it, if they did,
/// and the amount (negative for money out).
struct EntryRow: View {
  private static let day:
    Date.FormatStyle = .dateTime
      .month().day()

  @Environment(\.dynamicTypeSize)
  private var size
  let entry: Entry

  init(entry: Entry) {
    self.entry = entry
  }

  var body: some View {
    let layout = RowLayout.of(size)
    layout {
      VStack(
        alignment: .leading,
        spacing: 2
      ) {
        Text(entry.payee)
          .testID("bankText")
        details
          .font(.footnote)
      }
      .fullWidth(.leading)
      Text(
        entry.amount,
        format: .currency(
          code: entry.currency
        )
      )
      .testID("amount")
      .layoutPriority(1)
    }
  }

  @ViewBuilder
  private var details: some View {
    HStack(spacing: 4) {
      Text(entry.date, format: Self.day)
        .testID("date")
      if let name = entry.account?.title {
        Text(name)
          .testID("bankText")
      }
    }
    .foregroundStyle(.secondary)
    if entry.isPending {
      Text("Pending")
        .foregroundStyle(.orange)
    }
    if let choice = entry.choice {
      // A Label in a list leaves a wide
      // gap after its icon.
      HStack(spacing: 4) {
        Image(systemName: "pencil")
          .accessibilityHidden(true)
        Text(choice.title)
      }
      .foregroundStyle(.secondary)
    }
  }
}
