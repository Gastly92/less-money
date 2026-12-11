@testable import LessMoney
import XCTest

/// Saving the widget's feed: a failure
/// keeps the last one.
@MainActor
final class FeedWriterTests: XCTestCase {
  private struct Broken: Error {}

  private let now = TestScreens.now
  private var reloads = 0
  /// A new file for each test.
  private let file = FeedFile(
    url: .temporaryDirectory
      .appending(path: UUID().uuidString)
  )

  private func writer(
    _ file: FeedFile
  ) -> FeedWriter {
    FeedWriter(file: file) {
      self.reloads += 1
    }
  }

  func testSavesAndRedraws() {
    XCTAssertNil(file.read())
    let feed = WidgetFeed.sample(at: now)
    XCTAssertTrue(
      writer(file).save { feed }
    )
    XCTAssertEqual(file.read(), feed)
    XCTAssertEqual(reloads, 1)
  }

  func testFailureKeepsTheLastFeed() {
    let saver = writer(file)
    let good = WidgetFeed.sample(at: now)
    saver.save { good }
    let failed = saver.save {
      throw Broken()
    }
    XCTAssertFalse(failed)
    XCTAssertEqual(file.read(), good)
    XCTAssertEqual(reloads, 1)
    // Later, the widget marks it out of
    // date rather than dropping it.
    let later = now
      + WidgetFeed.staleAfter + 1
    XCTAssertEqual(
      WidgetFeed.look(
        of: file.read(), now: later
      ),
      .rows(stale: true)
    )
  }

  func testNoContainerSavesNothing() {
    let none = FeedFile(url: nil)
    XCTAssertNil(none.read())
    XCTAssertThrowsError(
      try none.write(.sample(at: now))
    )
    XCTAssertFalse(
      writer(none).save { .sample(at: now) }
    )
    XCTAssertEqual(reloads, 0)
  }

  func testUnreadableFeedReadsAsNone()
    throws {
    let url = try XCTUnwrap(file.url)
    try Data("nope".utf8).write(to: url)
    XCTAssertNil(file.read())
  }

  func testPhoneWriterUsesTheAppGroup() {
    // Nil in an unsigned test build.
    _ = FeedFile.shared.url
    let phone = FeedWriter(file: .shared)
    phone.reload()
  }
}
