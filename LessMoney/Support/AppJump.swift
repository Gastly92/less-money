import Foundation
import SwiftData

/// A screen jump in UI tests (`ScreenHost`):
/// everything a launch on the screen sets
/// up, set up again.
extension AppLaunch {
  /// Resets the store and settings for
  /// `screen` (`reset`) and gives the
  /// feed writer and refresher its views
  /// use. The widget's refresh button is
  /// set to run on those too, as the app
  /// sets it at launch: left alone, it
  /// kept the last screen's token and
  /// feed file.
  static func jump(
    _ context: ModelContext,
    defaults: UserDefaults,
    for screen: ScreenID
  ) throws -> (FeedWriter, Refresher) {
    let refresher = try reset(
      context,
      defaults: defaults,
      for: screen
    )
    let writer = feed(for: screen)
    let refresh = WidgetRefresh(
      refresher: refresher,
      writer: writer,
      defaults: defaults,
      context: context
    )
    RefreshIntent.action = {
      await refresh.run(now: $0)
    }
    return (writer, refresher)
  }
}
