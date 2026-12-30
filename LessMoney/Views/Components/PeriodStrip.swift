import SwiftUI

/// The latest periods side by side, oldest
/// first, each a button with a bar for
/// income and one for what was spent,
/// paler when the period isn't all there.
/// The chosen one is marked.
struct PeriodStrip: View {
  @Environment(\.dynamicTypeSize)
  private var size
  @ScaledMetric private var height: Double
  @Binding private var chosen: Int
  private let bars: [Spending.Bar]
  private let currency: String

  init(
    bars: [Spending.Bar],
    currency: String,
    chosen: Binding<Int>
  ) {
    self.bars = bars
    self.currency = currency
    _chosen = chosen
    _height = ScaledMetric(wrappedValue: 90)
  }

  var body: some View {
    VStack(alignment: .leading) {
      HStack(spacing: 4) {
        ForEach(bars) { bar in
          button(bar)
        }
      }
      legend
    }
  }

  private func button(
    _ bar: Spending.Bar
  ) -> some View {
    Button {
      chosen = bar.id
    } label: {
      column(bar)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(Text(bar.name))
    .accessibilityValue(
      Text("""
        Income \(money(bar.income)), \
        total spend \(money(bar.spent))
        """)
    )
    .accessibilityAddTraits(
      bar.id == chosen ? .isSelected : []
    )
    .testID("date")
  }

  private func column(
    _ bar: Spending.Bar
  ) -> some View {
    VStack {
      HStack(
        alignment: .bottom, spacing: 3
      ) {
        block(bar.incomeLevel, .green)
        block(bar.spentLevel, .indigo)
      }
      .opacity(bar.isPartial ? 0.5 : 1)
      .frame(
        height: height, alignment: .bottom
      )
      Text(bar.label)
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.4)
    }
    .padding(.vertical, 6)
    .fullWidth()
    .background(
      bar.id == chosen
        ? Color(.secondarySystemFill)
        : .clear,
      in: RoundedRectangle(cornerRadius: 8)
    )
    .contentShape(Rectangle())
  }

  /// A bar, `level` of the full height; a
  /// sliver for nothing.
  private func block(
    _ level: Double,
    _ color: Color
  ) -> some View {
    RoundedRectangle(cornerRadius: 3)
      .fill(color)
      .frame(
        width: 14,
        height: max(2, height * level)
      )
  }

  private var legend: some View {
    let layout = RowLayout.of(size)
    return layout {
      key("Income", .green)
      key("Total spend", .indigo)
    }
    .font(.caption)
    .accessibilityHidden(true)
  }

  private func key(
    _ title: LocalizedStringKey,
    _ color: Color
  ) -> some View {
    HStack(spacing: 4) {
      Image(systemName: "circle.fill")
        .foregroundStyle(color)
        .accessibilityHidden(true)
      Text(title)
    }
  }

  private func money(
    _ amount: Decimal
  ) -> String {
    amount.formatted(
      .currency(code: currency)
    )
  }
}
