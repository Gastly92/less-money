import SwiftUI

/// The widget's face for any feed: off,
/// empty, or the newest transactions with
/// when they were updated. Payees and
/// amounts are marked private, so iOS hides
/// them where the widget is redacted (e.g.
/// a locked phone). Compiled into the app
/// too, where snapshot tests draw it.
struct FeedView: View {
  private static let day:
    Date.FormatStyle = .dateTime
      .month().day()
  private static let time:
    Date.FormatStyle = .dateTime
      .month().day().hour().minute()

  let feed: WidgetFeed?
  /// To tell whether the feed is out of
  /// date.
  let now: Date

  init(feed: WidgetFeed?, now: Date) {
    self.feed = feed
    self.now = now
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      Text("Recent transactions")
        .font(.caption.bold())
        .foregroundStyle(.secondary)
      content
    }
    .frame(
      maxWidth: .infinity,
      maxHeight: .infinity,
      alignment: .topLeading
    )
  }

  @ViewBuilder
  private var content: some View {
    switch WidgetFeed.look(
      of: feed, now: now
    ) {
    case .off:
      Text("""
        Turn on the widget in Less Money \
        to see transactions here.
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
        rows(feed)
        updated(feed, stale: stale)
      }
    }
  }

  private func rows(
    _ feed: WidgetFeed
  ) -> some View {
    ForEach(feed.rows) { row in
      HStack(alignment: .firstTextBaseline) {
        payee(row)
        if row.isPending {
          Text("Pending")
            .foregroundStyle(.orange)
        }
        Spacer()
        amount(row)
      }
      .font(.footnote)
      .lineLimit(1)
    }
  }

  @ViewBuilder
  private func payee(
    _ row: WidgetFeed.Row
  ) -> some View {
    if let name = row.payee {
      Text(name)
        .privacySensitive()
        .accessibilityIdentifier("bankText")
    } else {
      Text("Details hidden")
        .foregroundStyle(.secondary)
    }
  }

  @ViewBuilder
  private func amount(
    _ row: WidgetFeed.Row
  ) -> some View {
    if let value = row.amount {
      Text(
        value,
        format: .currency(code: row.currency)
      )
      .privacySensitive()
      .accessibilityIdentifier("amount")
      // Never cut off: the payee gives way.
      .fixedSize()
    } else {
      Text(row.date, format: Self.day)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("date")
    }
  }

  private func updated(
    _ feed: WidgetFeed,
    stale: Bool
  ) -> some View {
    let when = feed.updated.formatted(
      Self.time
    )
    return HStack(spacing: 4) {
      Text("Updated \(when)")
      if stale {
        Text("Out of date")
          .foregroundStyle(.orange)
      }
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
  }
}
