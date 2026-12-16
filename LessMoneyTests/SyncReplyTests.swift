@testable import LessMoney
import SwiftData
import XCTest

/// Reading sync replies: what can't be
/// read, unknown kinds, days, and what
/// reaches the widget.
@MainActor
final class SyncReplyTests: XCTestCase {
  private typealias Pages = SyncPages

  private var store: ModelContainer?

  /// A reply that can't be read stores
  /// nothing.
  func testUnreadableReplies() throws {
    let bad: [[String: Any]] = [
      Pages.entry("t0", amount: "lots"),
      Pages.entry("t0", date: "Jan 14"),
    ]
    for entry in bad {
      XCTAssertThrowsError(
        try Pages.reply([
          Pages.page(added: [entry]),
        ])
      )
    }
    XCTAssertThrowsError(
      try Pages.reply([
        Pages.page(accounts: [
          Pages.account("a0", balance: ""),
        ]),
      ])
    )
  }

  /// Unknown kinds read as other accounts.
  func testUnknownKind() throws {
    let reply = try Pages.reply([
      Pages.page(accounts: [
        Pages.account("a0", kind: "pension"),
      ]),
    ])
    let page = try XCTUnwrap(
      reply.items.first
    )
    XCTAssertEqual(
      page.accounts.first?.kind, .other
    )
  }

  /// A day is noon in the phone's time
  /// zone, so it shows as that day.
  func testDayIsLocalNoon() throws {
    var tokyo = Calendar(
      identifier: .gregorian
    )
    tokyo.timeZone = try XCTUnwrap(
      TimeZone(identifier: "Asia/Tokyo")
    )
    let reply = try Pages.reply([
      Pages.page(added: [Pages.entry("t0")]),
    ])
    let day = try XCTUnwrap(
      reply.items.first?.changed.first?.day
    )
    let date = day.date(in: tokyo)
    XCTAssertEqual(
      tokyo.component(.day, from: date), 14
    )
    XCTAssertEqual(
      tokyo.component(.hour, from: date), 12
    )
  }

  /// The widget gets only a synced
  /// transaction's payee, amount, day and
  /// state: no account or source IDs.
  func testWidgetGetsOnlyItsFields() throws {
    let opened = try AppStore.open(
      inMemory: true
    )
    store = opened
    let context = opened.mainContext
    _ = try Syncing.apply(
      Pages.reply([
        Pages.page(
          accounts: [Pages.account("a0")],
          added: [Pages.entry("t0")]
        ),
      ]),
      in: context,
      now: TestScreens.now
    )
    let feed = try WidgetFeed.make(
      from: context.fetch(
        FetchDescriptor<Entry>()
      ),
      isOn: true,
      hidesDetails: false,
      now: TestScreens.now
    )
    let data = try JSONEncoder().encode(feed)
    let text = try XCTUnwrap(
      String(bytes: data, encoding: .utf8)
    )
    XCTAssertTrue(text.contains("Payee t0"))
    for id in ["a0", "t0", "i0", "Account"] {
      XCTAssertFalse(
        text.contains("\"\(id)"), id
      )
    }
  }
}
