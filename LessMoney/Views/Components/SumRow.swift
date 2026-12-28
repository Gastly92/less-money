import SwiftUI

/// A title and its sums, one amount per
/// currency: a kind of account on the
/// overview, with a chevron that turns
/// down while its accounts show, or Net
/// cash, which opens nothing.
struct SumRow: View {
  /// The chevron: pointing right, turned
  /// down while the row's accounts show,
  /// or unseen in a row that opens
  /// nothing, kept so amounts line up.
  enum Chevron {
    case closed, open, hidden
  }

  @Environment(\.dynamicTypeSize)
  private var size
  private let title: Text
  private let sums: [Overview.Sum]
  private let chevron: Chevron

  init(
    _ title: Text,
    sums: [Overview.Sum],
    chevron: Chevron
  ) {
    self.title = title
    self.sums = sums
    self.chevron = chevron
  }

  var body: some View {
    let layout = RowLayout.of(size)
    HStack {
      layout {
        title
          .font(.headline)
          .fullWidth(.leading)
        amounts
          .layoutPriority(1)
      }
      Image(systemName: "chevron.right")
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.tertiary)
        .rotationEffect(
          .degrees(chevron == .open ? 90 : 0)
        )
        .opacity(chevron == .hidden ? 0 : 1)
        .accessibilityHidden(true)
    }
  }

  @ViewBuilder
  private var amounts: some View {
    if sums.isEmpty {
      Text("No balance")
        .foregroundStyle(.secondary)
    } else {
      VStack(alignment: .trailing) {
        ForEach(sums) { sum in
          Text(
            sum.amount,
            format: .currency(
              code: sum.currency
            )
          )
          .testID("amount")
        }
      }
    }
  }
}
