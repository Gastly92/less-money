import Foundation
import WidgetKit

/// Saves the widget's feed, then has
/// WidgetKit draw the widget again.
@MainActor
struct FeedWriter {
  let file: FeedFile
  /// Asks WidgetKit to redraw the widget.
  let reload: @MainActor () -> Void

  init(
    file: FeedFile,
    reload: @escaping @MainActor () -> Void
      = Self.redraw
  ) {
    self.file = file
    self.reload = reload
  }

  /// Redraws the widget from its feed.
  static func redraw() {
    WidgetCenter.shared.reloadTimelines(
      ofKind: WidgetFeed.kind
    )
  }

  /// Saves the feed `make` gives. If making
  /// or writing it fails, the last feed
  /// stays (the widget marks it out of date
  /// a day on) and the widget isn't redrawn.
  @discardableResult
  func save(
    _ make: () throws -> WidgetFeed
  ) -> Bool {
    do {
      try file.write(make())
    } catch {
      return false
    }
    reload()
    return true
  }
}
