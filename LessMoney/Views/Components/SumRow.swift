import SwiftUI

/// A title and its sums, one amount per
/// currency: a kind of account on the
/// overview, with a chevron that turns
/// down while its accounts show, or Net
/// cash, which opens nothing and shows its
/// mood. Marked when a balance in the sums
/// is out of date, as its account is
/// (`AccountRow`).
struct SumRow: View {
  /// The chevron: pointing right, turned
  /// down while the row's accounts show,
  /// or unseen in a row that opens
  /// nothing, kept so amounts line up.
  /// None in a link, as the list draws
  /// its own.
  enum Chevron {
    case closed, open, hidden, link
  }

  @Environment(\.dynamicTypeSize)
  private var size
  private let title: Text
  private let sums: [Overview.Sum]
  private let isStale: Bool
  private let chevron: Chevron
  private let mood: Overview.Mood?

  init(
    _ title: Text,
    sums: [Overview.Sum],
    isStale: Bool,
    chevron: Chevron,
    mood: Overview.Mood? = nil
  ) {
    self.title = title
    self.sums = sums
    self.isStale = isStale
    self.chevron = chevron
    self.mood = mood
  }

  var body: some View {
    let layout = RowLayout.of(size)
    HStack {
      layout {
        name
          .fullWidth(.leading)
        amounts
          .layoutPriority(1)
      }
      if chevron != .link {
        arrow
      }
    }
  }

  private var arrow: some View {
    Image(systemName: "chevron.right")
      .font(.footnote.weight(.semibold))
      .foregroundStyle(.tertiary)
      .rotationEffect(
        .degrees(chevron == .open ? 90 : 0)
      )
      .opacity(chevron == .hidden ? 0 : 1)
      .accessibilityHidden(true)
  }

  /// The title, over the mark for an
  /// out-of-date balance.
  private var name: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 6) {
        title
        if let mood {
          MoneyBag(mood)
        }
      }
      .font(.headline)
      if isStale {
        Label(
          "Out of date",
          systemImage:
            "clock.badge.exclamationmark"
        )
        .font(.footnote)
        .foregroundStyle(.orange)
      }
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
