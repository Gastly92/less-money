import SwiftUI
import WidgetKit

/// The spending widget's face for any feed:
/// off, empty, details hidden, or what was
/// spent this month, over Net cash, the
/// month's income and (on the medium widget)
/// the difference, as many as fit, with a
/// note if the month's transactions begin
/// late, when it was updated and a refresh
/// button. The sums are those the app last
/// saved: how the user chose to count a
/// transaction is only on the phone, so the
/// widget can't fetch the totals itself.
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
              sums(feed, count)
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
    family == .systemSmall ? 2 : 3
  }

  @ViewBuilder
  private func sums(
    _ feed: WidgetFeed,
    _ count: Int
  ) -> some View {
    if let month = feed.month {
      let totals = month.totals
      if totals.isEmpty {
        Text("No spending yet")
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
        lines(only, count)
      }
      if let cash = feed.cash,
        !cash.isEmpty, count > 0 {
        line("Net cash", cash)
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

  /// The lines between what was spent and
  /// Net cash, which takes the first of the
  /// `count` there's room for.
  @ViewBuilder
  private func lines(
    _ sums: WidgetFeed.Totals,
    _ count: Int
  ) -> some View {
    if count > 1 {
      line("Income", [sums.income])
    }
    if count > 2 {
      line("Difference", [sums.difference])
    }
  }

  private func line(
    _ name: LocalizedStringKey,
    _ amounts: [WidgetFeed.Money]
  ) -> some View {
    HStack {
      Text(name)
        .foregroundStyle(.secondary)
      Spacer()
      ForEach(amounts) {
        WidgetAmount($0)
      }
    }
    .font(.footnote)
    .lineLimit(1)
    .minimumScaleFactor(0.7)
  }
}
