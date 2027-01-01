@testable import LessMoney
import XCTest

/// What tests of the widget's own fetch
/// share: its two files, new for each
/// test, and the backend's answers.
@MainActor
final class FetchRig {
  let now = TestScreens.now
  let feeds: FeedFile
  let fetches: FetchFile
  /// The saved token and address; a test
  /// may change it mid-fetch.
  var record: String? =
    "https://api.example\ntest-token"

  init() {
    let dir = URL.temporaryDirectory
    feeds = FeedFile(
      url: dir.appending(
        path: UUID().uuidString
      )
    )
    fetches = FetchFile(
      url: dir.appending(
        path: UUID().uuidString
      )
    )
  }

  static var utc: Calendar {
    var calendar = Calendar(
      identifier: .gregorian
    )
    calendar.timeZone = .gmt
    return calendar
  }

  func fetch(
    _ web: any Transport
  ) -> FeedFetch {
    FeedFetch(
      feeds: feeds,
      fetches: fetches,
      record: { self.record },
      transport: web,
      calendar: Self.utc
    )
  }

  /// A feed with no rows, `age` seconds
  /// old, for the saved token "s0".
  func feed(
    age: TimeInterval,
    isOn: Bool = true,
    hides: Bool = false,
    setup: String? = "s0"
  ) -> WidgetFeed {
    WidgetFeed(
      isOn: isOn,
      updated: now - age,
      rows: [],
      detail: WidgetFeed.Detail(
        hides: hides
      ),
      setup: setup
    )
  }

  /// Saves the app's feed: last refreshed
  /// `age` seconds before now.
  func app(
    age: TimeInterval,
    isOn: Bool = true,
    hides: Bool = false
  ) throws {
    try feeds.write(
      feed(
        age: age, isOn: isOn, hides: hides
      )
    )
  }

  /// Saves what the widget keeps after
  /// it has seen the app's feed as it is
  /// now.
  func seen(
    feed: WidgetFeed? = nil
  ) throws {
    let app = try XCTUnwrap(feeds.read())
    fetches.write(
      Fetched(
        feed: feed,
        seen: Fetched.stamp(of: app)
      )
    )
  }

  /// Notes an automatic refresh `ago`
  /// seconds before now, whatever was
  /// noted before.
  func paced(_ ago: TimeInterval) {
    XCTAssertTrue(
      fetches.claim(
        now - ago, every: -.infinity
      )
    )
  }

  /// One transaction as `/api/recent`
  /// sends it.
  static func line(
    _ name: String,
    date: String = "2026-01-30",
    currency: String? = "USD"
  ) -> [String: Any] {
    var line: [String: Any] = [
      "id": name,
      "payee": "Shop \(name)",
      "amount": "-4.5",
      "date": date,
      "pending": name == "t0",
    ]
    line["currency"] = currency
    return line
  }

  /// An answer from `/api/recent`: these
  /// transactions, and a bank for each of
  /// `errors` (nil: it answered).
  static func recent(
    _ lines: [[String: Any]],
    errors: [String?] = [nil],
    cash: String? = nil
  ) throws -> TestWeb.Reply {
    let items = errors.map { error in
      var item = ["item": "i0"]
      item["error"] = error
      return item
    }
    var body: [String: Any] = [
      "items": items,
      "transactions": lines,
    ]
    body["cash"] = cash.map {
      [["currency": "USD", "amount": $0]]
    }
    let data = try JSONSerialization.data(
      withJSONObject: body
    )
    return try TestWeb.reply(
      String(bytes: data, encoding: .utf8)
        ?? ""
    )
  }
}
