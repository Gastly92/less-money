import Foundation
import WidgetKit

/// Where the widget's feed is kept: the App
/// Group's file (`FeedFile`), or a fake in
/// tests.
protocol FeedStore {
  func read() -> WidgetFeed?
  func write(_ feed: WidgetFeed) throws
  /// Removes the feed: the widget then
  /// shows nothing.
  func clear() throws
}

extension FeedFile: FeedStore {}

/// Saves the widget's feed, then has
/// WidgetKit draw the widget again.
@MainActor
struct FeedWriter {
  /// What a save did.
  enum Saved: Equatable {
    /// The widget gets the new feed (or,
    /// for a more private one that couldn't
    /// be written, none).
    case done
    /// The last feed stays; the widget
    /// marks it out of date a day on.
    case kept
    /// The new feed hides what the last one
    /// shows, and neither writing it nor
    /// removing the last worked: the widget
    /// may still show what was hidden.
    case exposed

    /// Whether the Widget screen should warn
    /// that a change wasn't applied, given
    /// whether it did before.
    func warns(_ before: Bool) -> Bool {
      switch self {
      case .done:
        false
      case .kept:
        before
      case .exposed:
        true
      }
    }
  }

  let store: any FeedStore
  /// Asks WidgetKit to redraw the widget.
  let reload: @MainActor () -> Void

  init(
    store: any FeedStore,
    reload: @escaping @MainActor () -> Void
      = Self.redraw
  ) {
    self.store = store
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
  /// stays and the widget isn't redrawn,
  /// unless the new one is more private
  /// (turned off, or hiding details): then
  /// the last one is removed instead, so
  /// the widget never keeps showing what
  /// the user hid.
  func save(
    _ make: () throws -> WidgetFeed
  ) -> Saved {
    guard let feed = try? make() else {
      return .kept
    }
    if (try? store.write(feed)) != nil {
      reload()
      return .done
    }
    guard feed.hidesMore(than: store.read())
    else { return .kept }
    guard (try? store.clear()) != nil else {
      return .exposed
    }
    reload()
    return .done
  }
}
