import Foundation
import Security

/// The widget refreshing by itself, each
/// time iOS reloads it, whether or not
/// the app is running: it fetches the
/// newest transactions from the backend
/// (`POST /api/recent`), keeps them in
/// its own file (`Fetched`), then asks
/// the banks for their newest (`POST
/// /api/refresh`), which the next reload
/// shows. It reads the app token from the
/// Keychain (`SharedToken`) and touches
/// neither the app's store nor its feed.
/// Only with the widget on, and at most
/// once in `gap`, counting the app's own
/// refreshes and its background wakes
/// (`Wake`): each claims its turn in one
/// place (`FetchFile.claim`). A reload
/// the app asked for by
/// changing a setting or the token never
/// waits on the network, and a fetch
/// that ends after such a change is
/// dropped.
@MainActor
struct FeedFetch {
  /// How long between fetches: two hours,
  /// as between background wakes. iOS
  /// reloads the widget then or later.
  static let gap: TimeInterval = 7200
  /// How long after a change to what
  /// the widget shows it fetches again.
  static let soon: TimeInterval = 300
  /// How long each call may take: iOS
  /// gives a reload less time than the
  /// app.
  static let timeout: TimeInterval = 10

  /// The app's feed.
  let feeds: FeedFile
  /// The widget's own.
  let fetches: FetchFile
  /// The saved token and address
  /// (`Pairing.record`), nil when there's
  /// none or the iPhone hasn't been
  /// unlocked since it started.
  let record: () -> String?
  let transport: any Transport
  var calendar = Calendar.current

  /// As the widget runs it.
  static var live: Self {
    Self(
      feeds: .shared,
      fetches: .shared,
      record: {
        SharedToken.read(
          SharedToken.shared,
          copy: SecItemCopyMatching
        )
      },
      transport: URLSession.shared
    )
  }

  /// Fetches if it's time. Gives when the
  /// widget should next reload; nil
  /// (never, until the app reloads it)
  /// with the widget off or no token
  /// saved, when what was fetched is
  /// removed too.
  func run(now: Date) async -> Date? {
    guard let app = feeds.read(),
      app.isOn, app.setup != nil
    else {
      fetches.clear()
      return nil
    }
    let last = fetches.read()
    let stamp = Fetched.stamp(of: app)
    if last?.seen != stamp {
      // The app just changed what shows
      // (or the widget is new): draw
      // that now, fetch a little later.
      // What was fetched before goes.
      fetches.write(Fetched(seen: stamp))
      return now + Self.soon
    }
    let due = max(
      fetches.paced ?? .distantPast,
      app.updated
    ) + Self.gap
    if now < due {
      return due
    }
    // Claimed last, so that only a fetch
    // that goes out counts; a wake that
    // claimed just now leaves none.
    if let saved = record(),
      let pairing = Pairing(record: saved),
      fetches.claim(now, every: Self.gap) {
      await fetch(
        with: pairing,
        saved: saved,
        as: app,
        now: now
      )
    }
    return now + Self.gap
  }

  /// Whether the app's feed still has
  /// `app`'s settings and the Keychain
  /// still holds the record `saved`, and
  /// nothing cancelled the fetch: if
  /// not, what came back is dropped and
  /// nothing more is sent.
  private func holds(
    _ app: WidgetFeed,
    _ saved: String
  ) -> Bool {
    guard !Task.isCancelled,
      let current = feeds.read(),
      current.isOn,
      Fetched.stamp(of: current)
        == Fetched.stamp(of: app)
    else { return false }
    return record() == saved
  }

  /// Keeps the newest rows, if they came,
  /// then asks the banks: neither if
  /// something changed while the rows
  /// were on their way (`holds`).
  private func fetch(
    with pairing: Pairing,
    saved: String,
    as app: WidgetFeed,
    now: Date
  ) async {
    let wire = Wire(
      address: pairing.address,
      token: pairing.token,
      transport: transport,
      timeout: Self.timeout
    )
    let got = await rows(
      from: wire, hides: app.hides
    )
    guard holds(app, saved) else {
      return
    }
    if let got {
      let feed = WidgetFeed(
        isOn: true,
        updated: now,
        rows: got,
        detail: WidgetFeed.Detail(
          hides: app.hides
        ),
        setup: app.setup
      )
      fetches.write(
        Fetched(
          feed: feed,
          seen: Fetched.stamp(of: app)
        )
      )
    }
    _ = try? await wire.read(
      Asked.self,
      from: "api/refresh",
      body: Data("{}".utf8)
    )
  }

  /// The newest rows; nil if the call
  /// failed or a bank didn't answer.
  private func rows(
    from wire: Wire,
    hides: Bool
  ) async -> [WidgetFeed.Row]? {
    let reply = try? await wire.read(
      RecentReply.self,
      from: "api/recent",
      body: Data("{}".utf8)
    )
    guard let reply, reply.isWhole else {
      return nil
    }
    return reply.rows(
      hides: hides, calendar: calendar
    )
  }
}

/// The answer about the banks, which the
/// widget doesn't read.
private struct Asked: Decodable {}
