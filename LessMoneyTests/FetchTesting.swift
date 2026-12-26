@testable import LessMoney
import XCTest

/// What tests of the widget's own fetch
/// share: its two files, new for each
/// test, and the backend's answers.
@MainActor
struct FetchRig {
  let now = TestScreens.now
  let feeds: FeedFile
  let fetches: FetchFile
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
    let saved = record
    return FeedFetch(
      feeds: feeds,
      fetches: fetches,
      record: { saved },
      transport: web,
      calendar: Self.utc
    )
  }

  /// The app's feed: on, last refreshed
  /// `age` seconds before now.
  func app(
    age: TimeInterval,
    isOn: Bool = true,
    hides: Bool = false
  ) throws {
    try feeds.write(
      WidgetFeed(
        isOn: isOn,
        updated: now - age,
        rows: [],
        detail: WidgetFeed.Detail(
          hides: hides
        )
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
    errors: [String?] = [nil]
  ) throws -> TestWeb.Reply {
    let items = errors.map { error in
      var item = ["item": "i0"]
      item["error"] = error
      return item
    }
    let data = try JSONSerialization.data(
      withJSONObject: [
        "items": items,
        "transactions": lines,
      ]
    )
    return try TestWeb.reply(
      String(bytes: data, encoding: .utf8)
        ?? ""
    )
  }
}
