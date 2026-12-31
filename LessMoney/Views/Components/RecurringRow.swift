import SwiftUI

/// Something that repeats, or one expected:
/// its name, notes under it, and the amount
/// (negative for money out).
struct RecurringRow<Notes: View>: View {
  @Environment(\.dynamicTypeSize)
  private var size
  private let item: Recurring.Item
  private let notes: Notes

  init(
    _ item: Recurring.Item,
    @ViewBuilder notes: () -> Notes
  ) {
    self.item = item
    self.notes = notes()
  }

  var body: some View {
    let layout = RowLayout.of(size)
    layout {
      VStack(
        alignment: .leading,
        spacing: 2
      ) {
        Text(item.payee)
          .testID("bankText")
        notes
          .font(.footnote)
          .foregroundStyle(.secondary)
      }
      .fullWidth(.leading)
      Text(
        item.amount,
        format: .currency(
          code: item.currency
        )
      )
      .testID("amount")
      .layoutPriority(1)
    }
  }
}
