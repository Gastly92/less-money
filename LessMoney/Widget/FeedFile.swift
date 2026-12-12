import Foundation

/// The widget's feed on disk, in the App
/// Group's container, which the app writes
/// and the widget reads.
struct FeedFile {
  /// The shared file; nil without the App
  /// Group (an unsigned build).
  static let shared: Self = {
    let files = FileManager.default
    let dir = files.containerURL(
      forSecurityApplicationGroupIdentifier:
        WidgetFeed.group
    )
    return Self(
      url: dir?.appending(path: "feed.json")
    )
  }()

  /// Why writing failed.
  enum Problem: Error {
    /// No App Group container.
    case noContainer
  }

  let url: URL?

  /// The feed, or nil if there's none or it
  /// can't be read.
  func read() -> WidgetFeed? {
    guard let url,
      let data = try? Data(contentsOf: url)
    else { return nil }
    return try? JSONDecoder().decode(
      WidgetFeed.self, from: data
    )
  }

  /// Replaces the feed in one step: if
  /// writing fails, the last one stays.
  func write(_ feed: WidgetFeed) throws {
    guard let url else {
      throw Problem.noContainer
    }
    let data = try JSONEncoder().encode(feed)
    try data.write(to: url, options: .atomic)
  }

  /// Removes the feed (the widget then
  /// shows nothing).
  func clear() throws {
    guard let url else {
      throw Problem.noContainer
    }
    try FileManager.default
      .removeItem(at: url)
  }
}
