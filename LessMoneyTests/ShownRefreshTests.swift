@testable import LessMoney
import SwiftData
import XCTest

/// A refresh the user waits for says it's
/// under way until it ends, also among
/// those that follow asking the banks,
/// which say nothing.
@MainActor
final class ShownRefreshTests: XCTestCase,
  SyncTesting {
  private let defaults = UserDefaults(
    suiteName: "shown.\(UUID())"
  ) ?? .standard
  private let web = HeldWeb()

  private var phase: String? {
    defaults.string(forKey: AskPhase.key)
  }

  /// Waits once after asking, until
  /// `wait` yields.
  private func make(
    until wait: AsyncStream<Void>
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(
        "https://x.example\nt0"
      ),
      defaults: defaults,
      transport: web,
      waits: [5]
    ) { _ in
      for await _ in wait {
        break
      }
    }
  }

  /// Fulfilled once the screens are told
  /// `phase`.
  private func told(
    _ phase: String
  ) -> XCTestExpectation {
    XCTKVOExpectation(
      keyPath: AskPhase.key,
      object: defaults,
      expectedValue: phase
    )
  }

  /// Answers the ask and the first
  /// refresh, sent in either order, and
  /// waits until that one ended.
  private func answerFirst() async throws {
    let quiet = told("asked")
    await web.wait(for: 2)
    for (place, request) in await web.sent
      .enumerated() {
      let asks = request.url?
        .lastPathComponent == "refresh"
      try await web.answer(
        place,
        with: asks
          ? AskWeb.asked(true)
          : AskWeb.synced()
      )
    }
    await fulfillment(
      of: [quiet], timeout: 5
    )
  }

  /// During the wait, a second tap shows
  /// until its own refresh ends, and
  /// opening the app shows while it joins
  /// the one that follows. The banks are
  /// asked once.
  func testShownAmongQuietOnes()
    async throws {
    let (wait, gate) = AsyncStream
      .makeStream(of: Void.self)
    let refresher = make(until: wait)
    let context = try context()
    let day = now
    let first = Task {
      await refresher.refreshNow(
        in: context, now: day
      )
    }
    try await answerFirst()
    let second = Task {
      await refresher.refreshNow(
        in: context, now: day
      )
    }
    await web.wait(for: 3)
    XCTAssertEqual(phase, "refreshing")
    try await web.answer(
      2, with: AskWeb.synced()
    )
    await second.value
    XCTAssertEqual(phase, "asked")
    gate.yield()
    await web.wait(for: 4)
    XCTAssertEqual(phase, "asked")
    let joined = told("refreshing")
    let opened = Task {
      await refresher.run(
        in: context, now: day
      )
    }
    await fulfillment(
      of: [joined], timeout: 5
    )
    try await web.answer(
      3, with: AskWeb.synced()
    )
    await opened.value
    await first.value
    XCTAssertNil(phase)
    let asks = await web.sent.filter {
      $0.url?.lastPathComponent
        == "refresh"
    }
    XCTAssertEqual(asks.count, 1)
    let sent = await web.sent
    XCTAssertEqual(sent.count, 4)
  }

  /// Removing the token ends it at once,
  /// though the reply is still out.
  func testRemovingTheTokenEndsIt()
    async throws {
    let (wait, _) = AsyncStream
      .makeStream(of: Void.self)
    let refresher = make(until: wait)
    let context = try context()
    let day = now
    let opened = Task {
      await refresher.run(
        in: context, now: day
      )
    }
    await web.wait(for: 1)
    XCTAssertEqual(phase, "refreshing")
    refresher.removeToken()
    XCTAssertNil(phase)
    try await web.answer(
      0, with: AskWeb.synced()
    )
    await opened.value
    XCTAssertNil(phase)
  }
}
