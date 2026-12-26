import Foundation

/// What the widget last fetched by itself
/// (`FeedFetch`), kept beside the app's
/// feed in the App Group's container.
/// Only the widget writes and reads it;
/// the app's feed stays the app's, so a
/// fetch can never undo a setting.
struct Fetched: Codable, Equatable {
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

/// `Fetched` on disk, and beside it when
/// an automatic refresh last ran (the
/// widget's own, or a background wake),
/// which outlasts the widget being
/// turned off.
struct FetchFile: Sendable {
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
  /// keeping what it saw.
  func dropFeed() {
    if var last = read() {
      last.feed = nil
      write(last)
    }
  }

  /// Where the time of the last
  /// automatic refresh is kept.
  private var mark: URL? {
    url?.appendingPathExtension("pace")
  }

  /// The file whose lock a claim holds.
  var lock: URL? {
    mark?.appendingPathExtension("lock")
  }

  /// When an automatic refresh last ran.
  var paced: Date? {
    guard let mark,
      let text = try? String(
        contentsOf: mark, encoding: .utf8
      ),
      let time = Double(text)
    else { return nil }
    return Date(
      timeIntervalSinceReferenceDate: time
    )
  }

  /// Claims an automatic refresh at
  /// `now`: true, noting the time, unless
  /// one ran within `gap`. The widget and
  /// the app are two processes, so the
  /// check and the note happen under a
  /// file lock, held only for these
  /// lines and freed by iOS if either
  /// dies: of two that claim at once,
  /// one gets it. It never waits: if the
  /// lock is taken, or can't be opened,
  /// or the time can't be noted, the
  /// answer is false and this automatic
  /// refresh is skipped. Without the App
  /// Group there's nothing shared to
  /// pace against: always true.
  func claim(
    _ now: Date,
    every gap: TimeInterval
  ) -> Bool {
    guard let mark, let lock else {
      return true
    }
    let held = open(
      lock.path, O_CREAT | O_RDWR, 0o644
    )
    guard held >= 0 else {
      return false
    }
    defer { close(held) }
    guard
      flock(held, LOCK_EX | LOCK_NB) == 0
    else { return false }
    if let last = paced, now < last + gap {
      return false
    }
    let time =
      now.timeIntervalSinceReferenceDate
    let noted: Void? = try? "\(time)".write(
      to: mark,
      atomically: true,
      encoding: .utf8
    )
    return noted != nil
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
