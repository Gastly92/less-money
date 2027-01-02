import SwiftUI
import WidgetKit

// Only WidgetKit runs this file (tests
// can't), so it holds no decisions: those
// are in LessMoney/Widget/, compiled into
// the app too, where tests run them.

@main
struct LessMoneyWidgets: WidgetBundle {
  var body: some Widget {
    RecentWidget()
    MonthWidget()
  }
}

/// What was spent this month, and Net cash,
/// from the same feed. A tap opens the app.
struct MonthWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(
      kind: "MonthSpending",
      provider: MonthProvider()
    ) { moment in
      MonthFace(moment: moment)
        .containerBackground(
          .background, for: .widget
        )
    }
    .configurationDisplayName(
      "Spending this month"
    )
    .description(
      "This month's spending, and your Net cash."
    )
    .supportedFamilies([
      .systemSmall, .systemMedium,
    ])
  }
}

/// The month's face in the size the widget
/// was added in.
struct MonthFace: View {
  @Environment(\.widgetFamily)
  private var family
  let moment: FeedMoment

  var body: some View {
    MonthView(
      feed: moment.feed,
      now: moment.date,
      family: family
    )
  }
}

/// Shows the app's feed, which alone has
/// the sums. The app reloads the widget
/// whenever it writes one.
struct MonthProvider: TimelineProvider {
  func placeholder(
    in context: Context
  ) -> FeedMoment {
    FeedMoment(
      date: .now,
      feed: .sample(at: .now)
    )
  }

  func getSnapshot(
    in context: Context,
    completion: @escaping (FeedMoment) -> Void
  ) {
    let now = Date.now
    let feed = context.isPreview
      ? .sample(at: now)
      : FeedFile.shared.read()
    completion(
      FeedMoment(date: now, feed: feed)
    )
  }

  func getTimeline(
    in context: Context,
    completion: @escaping (
      Timeline<FeedMoment>
    ) -> Void
  ) {
    let feed = FeedFile.shared.read()
    let moments = WidgetFeed.redraws(
      of: feed, from: .now
    )
    .map {
      FeedMoment(date: $0, feed: feed)
    }
    completion(
      Timeline(
        entries: moments, policy: .never
      )
    )
  }
}

/// The newest transactions, from the feed
/// the app writes: three on the medium
/// widget, as many as fit on the large
/// one. A tap opens the app.
struct RecentWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(
      kind: WidgetFeed.kind,
      provider: FeedProvider()
    ) { moment in
      FeedFace(moment: moment)
        .containerBackground(
          .background, for: .widget
        )
    }
    .configurationDisplayName(
      "Recent transactions"
    )
    .description(
      "Your newest transactions in Less Money."
    )
    .supportedFamilies([
      .systemMedium, .systemLarge,
    ])
  }
}

/// The feed's face in the size the widget
/// was added in.
struct FeedFace: View {
  @Environment(\.widgetFamily)
  private var family
  let moment: FeedMoment

  var body: some View {
    FeedView(
      feed: moment.feed,
      now: moment.date,
      family: family
    )
  }
}

/// The feed at one moment.
struct FeedMoment: TimelineEntry {
  let date: Date
  let feed: WidgetFeed?
}

/// Shows the app's feed or what the
/// widget fetched itself, whichever is
/// newer (`WidgetFeed.current`). The app
/// reloads the widget whenever it writes
/// a feed; iOS reloads it through the
/// day, when it fetches (`FeedFetch`).
struct FeedProvider: TimelineProvider {
  func placeholder(
    in context: Context
  ) -> FeedMoment {
    FeedMoment(
      date: .now,
      feed: .sample(at: .now)
    )
  }

  func getSnapshot(
    in context: Context,
    completion: @escaping (FeedMoment) -> Void
  ) {
    let now = Date.now
    let feed = context.isPreview
      ? .sample(at: now)
      : WidgetFeed.current
    completion(
      FeedMoment(date: now, feed: feed)
    )
  }

  func getTimeline(
    in context: Context,
    completion: @escaping @Sendable (
      Timeline<FeedMoment>
    ) -> Void
  ) {
    Task { @MainActor in
      let next = await FeedFetch.live
        .run(now: .now)
      let feed = WidgetFeed.current
      let moments = WidgetFeed.redraws(
        of: feed, from: .now
      )
      .map {
        FeedMoment(date: $0, feed: feed)
      }
      let policy = next.map(
        TimelineReloadPolicy.after
      ) ?? .never
      completion(
        Timeline(
          entries: moments, policy: policy
        )
      )
    }
  }
}
