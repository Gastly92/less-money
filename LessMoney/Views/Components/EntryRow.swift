import SwiftUI

/// One transaction: who, when, on which
/// account, whether it's still pending, and
/// the amount (negative for money out).
struct EntryRow: View {
  private static let day:
    Date.FormatStyle = .dateTime
      .month().day()

  let entry: Entry

  init(entry: Entry) {
    self.entry = entry
  }

  var body: some View {
    HStack(alignment: .firstTextBaseline) {
      VStack(
        alignment: .leading,
        spacing: 2
      ) {
        Text(entry.payee)
        details
          .font(.footnote)
      }
      Spacer()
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
      if let name = entry.account?.name {
        Text(name)
      }
    }
    .foregroundStyle(.secondary)
    if entry.isPending {
      Text("Pending")
        .foregroundStyle(.orange)
    }
  }
}
