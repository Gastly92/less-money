import Foundation
import SwiftData

/// What the widget's refresh button does
/// (`RefreshIntent`), in the app's
/// process, with or without the app on
/// screen: refreshes the linked banks,
/// then saves the widget's feed and has
/// the widget drawn again. If the refresh
/// fails, or Plaid is still getting a
/// bank's transactions, the feed keeps
/// what's stored, dated when a refresh
/// last got everything, and says so (as
/// `FeedSync` does when the app is
/// open). Without a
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
    let saved = writer.save {
      try feed(at: now)
    }
    let key = WidgetFeed.unsavedKey
    let before = defaults.bool(forKey: key)
    defaults.set(
      saved.warns(before), forKey: key
    )
  }

  /// The feed for what's stored, as the
  /// widget's settings have it and the
  /// refresh left it.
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
    .after(
      refresh: defaults.string(
        forKey: SyncResult.key
      ),
      good: defaults.double(
        forKey: SyncResult.doneKey
      )
    )
  }
}
