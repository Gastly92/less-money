import SwiftUI
import WidgetKit

/// The spending widget's face for any feed:
/// off, empty, details hidden, or what was
/// spent this month, over its income (and,
/// on the medium widget, as much as fits of
/// the difference and the month before),
/// with a note if something isn't in the
/// totals, when it was updated and a refresh
/// button. The totals are those the app
/// last saved: how the user chose to count
/// a transaction is only on the phone, so
/// the widget can't fetch them itself.
/// Compiled into the app too, where
/// snapshot tests draw it.
struct MonthView: View {
  let feed: WidgetFeed?
  let now: Date
  var family = WidgetFamily.systemMedium

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(alignment: .top) {
        title
          .font(.caption.bold())
          .lineLimit(1)
          .minimumScaleFactor(0.6)
          .foregroundStyle(.secondary)
        Spacer()
        if look != .off {
          RefreshButton()
        }
      }
      content
    }
    .frame(
      maxWidth: .infinity,
      maxHeight: .infinity,
      alignment: .topLeading
    )
  }

  private var look: WidgetFeed.Look {
    WidgetFeed.look(of: feed, now: now)
  }

  /// Names the month, so a widget not
  /// updated since the last one never
  /// passes for this one's.
  private var title: some View {
    if let month = feed?.month {
      let name = month.start.formatted(
        .dateTime.month(.wide)
      )
      return Text("\(name) spending")
    }
    return Text("Spending")
  }

  @ViewBuilder
  private var content: some View {
    switch look {
    case .off:
      Text("""
        Turn on the widget in Less Money \
        to see spending here.
        """)
      .font(.footnote)
    case .empty:
      Text("""
        No transactions yet. Link a bank \
        in Less Money to see them here.
        """)
      .font(.footnote)
    case .rows(let stale):
      if let feed {
        // As many lines as fit, so none is
        // cut off at any text size. Dimmed
        // while a refresh runs.
        ViewThatFits(in: .vertical) {
          ForEach(
            (0...most).reversed(), id: \.self
          ) { count in
            VStack(
              alignment: .leading,
              spacing: 2
            ) {
              sums(feed.month, count)
              UpdatedLine(
                feed: feed, isStale: stale
              )
              .lineLimit(1)
              .minimumScaleFactor(0.6)
            }
          }
        }
        .invalidatableContent()
      }
    }
  }

  /// How many lines under what was spent,
  /// at most.
  private var most: Int {
    family == .systemSmall ? 1 : 3
  }

  @ViewBuilder
  private func sums(
    _ month: WidgetFeed.Month?,
    _ count: Int
  ) -> some View {
    if let month {
      let totals = month.totals
      if totals.isEmpty {
        (month.isPartial
          ? Text("Nothing counted yet")
          : Text("No spending yet"))
          .font(.footnote)
      }
      ForEach(totals) {
        WidgetAmount($0.spent)
          .font(.title2.bold())
          .lineLimit(1)
          .minimumScaleFactor(0.5)
      }
      if let only = totals.first,
        totals.count == 1 {
        lines(
          only,
          month.isBeforePartial
            ? min(count, 2) : count
        )
      }
      if month.isPartial {
        Text("May be incomplete")
          .font(.caption2)
          .lineLimit(1)
          .minimumScaleFactor(0.6)
          .foregroundStyle(.secondary)
      }
    } else {
      Text("Details hidden")
        .font(.footnote)
        .foregroundStyle(.secondary)
    }
  }

  /// The first `count` of the lines under
  /// what was spent.
  @ViewBuilder
  private func lines(
    _ sums: WidgetFeed.Totals,
    _ count: Int
  ) -> some View {
    if count > 0 {
      line(
        "Income", WidgetAmount(sums.income)
      )
    }
    if count > 1 {
      line(
        "Difference",
        WidgetAmount(
          sums.income.value
            - sums.spent.value,
          sums.id
        )
      )
    }
    if count > 2 {
      line(
        "Spent the month before",
        WidgetAmount(sums.before)
      )
    }
  }

  private func line(
    _ name: LocalizedStringKey,
    _ amount: WidgetAmount
  ) -> some View {
    HStack {
      Text(name)
        .foregroundStyle(.secondary)
      Spacer()
      amount
    }
    .font(.footnote)
    .lineLimit(1)
    .minimumScaleFactor(0.7)
  }
}
