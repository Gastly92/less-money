import BackgroundTasks
import Foundation

/// The part of `BGTaskScheduler` the app
/// uses, so tests can fake it.
protocol WakeScheduler {
  func submit(
    _ taskRequest: BGTaskRequest
  ) throws
}

extension BGTaskScheduler: WakeScheduler {}

/// Refreshing through the day: iOS wakes
/// the app in the background now and
/// then (`BGAppRefreshTask`), and the
/// app runs what the widget's refresh
/// button runs (`WidgetRefresh`). iOS
/// picks the times, by battery and how
/// often the app is used, and wakes
/// nothing once the app is swiped away,
/// until it's next opened, or while
/// Background App Refresh is off in
/// Settings. Only with the widget on and
/// a token saved: each wake asks the
/// banks, which Plaid's paid plans bill.
@MainActor
struct Wake {
  /// The task's name, also listed in
  /// `Info.plist`.
  static let id =
    "com.gastly92.lessmoney.refresh"
  /// The least time before the next
  /// wake: two hours, so twelve a day at
  /// most.
  static let gap: TimeInterval = 7200

  let refresh: WidgetRefresh
  var scheduler: any WakeScheduler =
    BGTaskScheduler.shared

  /// Asks iOS for a wake no sooner than
  /// `gap` after `now`, in place of any
  /// asked for before. False, asking for
  /// none, with the widget off or no
  /// token to read. iOS may refuse (the
  /// simulator always does): then the
  /// next ask counts.
  @discardableResult
  static func plan(
    for refresher: Refresher,
    from now: Date,
    with scheduler: any WakeScheduler =
      BGTaskScheduler.shared
  ) -> Bool {
    let isOn = refresher.defaults.bool(
      forKey: WidgetFeed.onKey
    )
    guard isOn, refresher.pairing != nil
    else { return false }
    let request = BGAppRefreshTaskRequest(
      identifier: id
    )
    request.earliestBeginDate = now + gap
    try? scheduler.submit(request)
    return true
  }

  /// What a wake does: asks for the next
  /// one, then refreshes. iOS gives a
  /// wake about half a minute and
  /// cancels this task when time is up:
  /// the refresh is `timed`, so it stops
  /// at once with the task, the feed
  /// keeps its rows and the time a
  /// refresh last got everything, and
  /// the next refresh catches up. Within
  /// `gap` of the widget's own fetch it
  /// only asks for the next wake.
  func run(now: Date = .now) async {
    let planned = Self.plan(
      for: refresh.refresher,
      from: now,
      with: scheduler
    )
    // The widget fetches by itself too
    // (`FeedFetch`): the two share one
    // pace, so a wake soon after it does
    // nothing, and notes its own time.
    let fetches = refresh.writer.fetches
    let last = fetches.read()?.tried
      ?? .distantPast
    guard planned, now >= last + Self.gap
    else { return }
    fetches.stamp(now)
    await refresh.run(now: now, timed: true)
  }
}
