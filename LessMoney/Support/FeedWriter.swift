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
  /// What the widget fetched itself
  /// (`FeedFetch`); no file in tests
  /// that don't give one.
  let fetches: FetchFile
  /// Asks WidgetKit to redraw the widget.
  let reload: @MainActor () -> Void

  init(
    store: any FeedStore,
    fetches: FetchFile = FetchFile(url: nil),
    reload: @escaping @MainActor () -> Void
      = Self.redraw
  ) {
    self.store = store
    self.fetches = fetches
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
  /// the user hid. Rows the widget
  /// fetched itself that the new feed
  /// wouldn't let show (off, details
  /// hidden or shown, another token) are
  /// dropped first, and count as shown
  /// if that fails.
  func save(
    _ make: () throws -> WidgetFeed
  ) -> Saved {
    guard let feed = try? make() else {
      return .kept
    }
    let fetched = fetches.read()?.feed
    if fetched?.fits(feed) == false {
      fetches.dropFeed()
    }
    if (try? store.write(feed)) != nil {
      reload()
      return .done
    }
    let shown = WidgetFeed.shown(
      app: store.read(),
      fetched: fetches.read()?.feed
    )
    guard feed.hidesMore(than: shown)
    else { return .kept }
    guard (try? store.clear()) != nil else {
      return .exposed
    }
    reload()
    return .done
  }
}
