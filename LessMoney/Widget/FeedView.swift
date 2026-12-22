import AppIntents
import SwiftUI
import WidgetKit

/// The widget's face for any feed: off,
/// empty, or the newest transactions (up
/// to three on the medium widget; on the
/// large one as many as fit, up to
/// `WidgetFeed.limit`) with
/// when they were updated, and a button
/// that refreshes them (`RefreshIntent`)
/// unless it's off. Payees and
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
          refresh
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

  /// Refreshes without opening the app;
  /// a tap anywhere else opens it.
  private var refresh: some View {
    Button(intent: RefreshIntent()) {
      Label(
        "Refresh",
        systemImage: "arrow.clockwise"
      )
      .labelStyle(.iconOnly)
      .font(.subheadline.bold())
      .foregroundStyle(.tint)
      .frame(
        minWidth: 36,
        minHeight: 24,
        alignment: .topTrailing
      )
      .contentShape(.rect)
    }
    .buttonStyle(.plain)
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
        note(feed, stale: false)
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
              updated(feed, stale: stale)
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
      note(feed, stale: stale)
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
    // One line, cut short if need be:
    // wrapped, it would cost a row.
    .lineLimit(1)
  }

  /// Why the rows may be behind, if they
  /// may.
  @ViewBuilder
  private func note(
    _ feed: WidgetFeed,
    stale: Bool
  ) -> some View {
    switch feed.problem {
    case .failed:
      Text("Couldn't refresh")
        .foregroundStyle(.orange)
    case .preparing:
      Text("Getting transactions")
    case nil:
      if stale {
        Text("Out of date")
          .foregroundStyle(.orange)
      }
    }
  }
}
