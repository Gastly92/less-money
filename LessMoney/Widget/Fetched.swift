import Foundation

/// What the widget last fetched by itself
/// (`FeedFetch`), kept beside the app's
/// feed in the App Group's container.
/// Only the widget writes and reads it;
/// the app's feed stays the app's, so a
/// fetch can never undo a setting.
struct Fetched: Codable, Equatable {
  /// When the widget last tried, whether
  /// or not it worked.
  var tried: Date
  /// What it last got: on, without a
  /// problem, dated when it was fetched.
  var feed: WidgetFeed?
  /// The app's feed's token ID and
  /// setting for details when the widget
  /// last looked (`stamp(of:)`): a reload
  /// after either changed draws at once
  /// and fetches later.
  var seen: String?

  /// What `seen` keeps of the app's feed.
  static func stamp(
    of app: WidgetFeed
  ) -> String {
    "\(app.setup ?? "") \(app.hides)"
  }
}

/// `Fetched` on disk.
struct FetchFile {
  /// The shared file; nil without the App
  /// Group (an unsigned build).
  static let shared = Self(
    url: FeedFile.shared.url?
      .deletingLastPathComponent()
      .appending(path: "fetched.json")
  )

  let url: URL?

  func read() -> Fetched? {
    guard let url,
      let data = try? Data(contentsOf: url)
    else { return nil }
    return try? JSONDecoder().decode(
      Fetched.self, from: data
    )
  }

  /// Replaces it in one step. If that
  /// fails the last one stays: the widget
  /// then tries again sooner.
  func write(_ fetched: Fetched) {
    guard let url,
      let data = try? JSONEncoder()
        .encode(fetched)
    else { return }
    try? data.write(
      to: url, options: .atomic
    )
  }

  /// Drops the rows the widget fetched,
  /// keeping when it tried and what it
  /// saw.
  func dropFeed() {
    if var last = read() {
      last.feed = nil
      write(last)
    }
  }

  /// Notes an automatic refresh at `now`,
  /// the widget's or a background wake's:
  /// the two share one pace.
  func stamp(_ now: Date) {
    var last = read()
      ?? Fetched(tried: now)
    last.tried = now
    write(last)
  }

  func clear() {
    if let url {
      try? FileManager.default
        .removeItem(at: url)
    }
  }
}

extension WidgetFeed {
  /// What the widget shows: the app's
  /// feed, or what the widget fetched
  /// itself when that's newer. The app's
  /// feed decides whether anything shows
  /// and whether details do, so what was
  /// fetched under another setting, or
  /// for another saved token, is never
  /// shown (`fits`).
  static func shown(
    app: Self?,
    fetched: Self?
  ) -> Self? {
    guard let app, let fetched,
      fetched.fits(app),
      fetched.updated > app.updated
    else { return app }
    return fetched
  }

  /// What the widget shows now, from the
  /// App Group's files.
  static var current: Self? {
    shown(
      app: FeedFile.shared.read(),
      fetched: FetchFile.shared.read()?.feed
    )
  }
}
