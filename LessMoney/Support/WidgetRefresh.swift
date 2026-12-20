import Foundation
import SwiftData

/// What the widget's refresh button does
/// (`RefreshIntent`), in the app's
/// process, with or without the app on
/// screen: refreshes the linked banks,
/// then saves the widget's feed and has
/// the widget drawn again. If the refresh
/// fails, the feed keeps what's stored and
/// its last time, and says so. Without a
/// token to read (none saved, or the
/// iPhone not unlocked since it started),
/// it leaves the feed as it is.
@MainActor
struct WidgetRefresh {
  let refresher: Refresher
  let writer: FeedWriter
  /// The widget's settings.
  let defaults: UserDefaults
  let context: ModelContext

  func run(now: Date) async {
    guard refresher.pairing != nil else {
      return
    }
    await refresher.run(
      in: context, now: now
    )
    let last = writer.store.read()
    let saved = writer.save {
      let made = try feed(at: now)
      return refresher.worked ? made
        : made.unrefreshed(since: last)
    }
    let key = WidgetFeed.unsavedKey
    let before = defaults.bool(forKey: key)
    defaults.set(
      saved.warns(before), forKey: key
    )
  }

  /// The feed for what's stored, as the
  /// widget's settings have it.
  private func feed(
    at now: Date
  ) throws -> WidgetFeed {
    try .make(
      from: context.fetch(
        FetchDescriptor<Entry>()
      ),
      isOn: defaults.bool(
        forKey: WidgetFeed.onKey
      ),
      hidesDetails: defaults.bool(
        forKey: WidgetFeed.hidesKey
      ),
      now: now
    )
  }
}
