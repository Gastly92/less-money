import SwiftUI
import WidgetKit

/// The widget's face for any feed: off,
/// empty, or the newest transactions (up
/// to three on the medium widget; on the
/// large one as many as fit, up to
/// `WidgetFeed.limit`) with
/// when they were updated, and a button
/// that refreshes them (`RefreshIntent`)
/// unless it's off. A nicknamed account's
/// nickname follows the payee where the
/// row has room for all of it. Payees,
/// nicknames and
/// amounts are marked private, so iOS hides
/// them where the widget is redacted (e.g.
/// a locked phone). Compiled into the app
/// too, where snapshot tests draw it.
struct FeedView: View {
  private static let day:
    Date.FormatStyle = .dateTime
      .month().day()

  let feed: WidgetFeed?
  /// To tell whether the feed is out of
  /// date.
  let now: Date
  /// How many transactions at most.
  private let most: Int

  init(
    feed: WidgetFeed?,
    now: Date,
    family: WidgetFamily = .systemMedium
  ) {
    self.feed = feed
    self.now = now
    most = family == .systemLarge
      ? WidgetFeed.limit : WidgetFeed.few
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(alignment: .top) {
        Text("Recent transactions")
          .font(.caption.bold())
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

  @ViewBuilder
  private var content: some View {
    switch look {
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
      if let feed {
        FeedNote(feed: feed, isStale: false)
          .font(.caption2)
          .foregroundStyle(.secondary)
      }
    case .rows(let stale):
      if let feed {
        // The most rows that fit above
        // the note, so none is cut off at
        // any text size. Dimmed while a
        // refresh from the button runs.
        ViewThatFits(in: .vertical) {
          ForEach(
            feed.counts(upTo: most),
            id: \.self
          ) { count in
            VStack(
              alignment: .leading,
              spacing: 6
            ) {
              rows(feed, count)
              UpdatedLine(
                feed: feed, isStale: stale
              )
            }
          }
        }
        .invalidatableContent()
      }
    }
  }

  private func rows(
    _ feed: WidgetFeed,
    _ count: Int
  ) -> some View {
    ForEach(feed.rows.prefix(count)) { row in
      // The nickname goes where the row
      // is too narrow for all of it: the
      // payee is never cut short for it.
      ViewThatFits(in: .horizontal) {
        line(row, account: row.account)
        line(row, account: nil)
      }
      .font(.footnote)
      .lineLimit(1)
    }
  }

  private func line(
    _ row: WidgetFeed.Row,
    account: String?
  ) -> some View {
    HStack(alignment: .firstTextBaseline) {
      payee(row)
      if let account {
        Text(account)
          .foregroundStyle(.secondary)
          .privacySensitive()
          .accessibilityIdentifier(
            "bankText"
          )
      }
      if row.isPending {
        Text("Pending")
          .foregroundStyle(.orange)
          // Never cut off: the payee
          // gives way.
          .fixedSize()
      }
      Spacer()
      amount(row)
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
      WidgetAmount(value, row.currency)
        // Never cut off: the payee gives
        // way.
        .fixedSize()
    } else {
      Text(row.date, format: Self.day)
        .foregroundStyle(.secondary)
        .accessibilityIdentifier("date")
    }
  }
}
