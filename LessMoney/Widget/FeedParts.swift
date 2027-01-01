import AppIntents
import SwiftUI

/// Refreshes without opening the app; a tap
/// anywhere else on a widget opens it.
struct RefreshButton: View {
  var body: some View {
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
}

/// When a widget's feed was updated, and
/// why it may be behind, if it may.
struct UpdatedLine: View {
  private static let time:
    Date.FormatStyle = .dateTime
      .month().day().hour().minute()

  let feed: WidgetFeed
  let isStale: Bool

  var body: some View {
    let when = feed.updated.formatted(
      Self.time
    )
    let text = Text("Updated \(when)")
    let note = FeedNote(
      feed: feed, isStale: isStale
    )
    // The note goes under it on a small
    // widget.
    ViewThatFits(in: .horizontal) {
      HStack(spacing: 4) {
        text
        note
      }
      VStack(alignment: .leading) {
        text
        note
      }
    }
    .font(.caption2)
    .foregroundStyle(.secondary)
  }
}

/// Why a feed may be behind, if it may.
struct FeedNote: View {
  let feed: WidgetFeed
  let isStale: Bool

  var body: some View {
    switch feed.problem {
    case .failed:
      Text("Couldn't refresh")
        .foregroundStyle(.orange)
    case .preparing:
      Text("Getting transactions")
    case nil:
      if isStale {
        Text("Out of date")
          .foregroundStyle(.orange)
      }
    }
  }
}

/// An amount in a widget, which iOS hides
/// where the widget is redacted (e.g. a
/// locked phone).
struct WidgetAmount: View {
  private let value: Decimal
  private let currency: String

  var body: some View {
    Text(
      value,
      format: .currency(code: currency)
    )
    .privacySensitive()
    .accessibilityIdentifier("amount")
  }

  init(
    _ value: Decimal,
    _ currency: String
  ) {
    self.value = value
    self.currency = currency
  }

  init(_ money: WidgetFeed.Money) {
    self.init(money.value, money.currency)
  }
}
