import BackgroundTasks
@testable import LessMoney
import XCTest

/// iOS's scheduler for tests: keeps what
/// was asked for, or refuses as the
/// simulator does.
final class FakeWakes: WakeScheduler {
  private(set) var asked:
    [BGTaskRequest] = []
  var refuses = false

  func submit(
    _ taskRequest: BGTaskRequest
  ) throws {
    if refuses {
      throw CocoaError(.featureUnsupported)
    }
    asked.append(taskRequest)
  }
}

/// A backend for tests that answers
/// `api/refresh` with the next of its
/// `asks` and anything else with the
/// next of its `syncs`, as `RoutedWeb`
/// does; out of answers, a request
/// hangs until its task is cancelled, as
/// one cut off by iOS is.
actor StallWeb: Transport {
  private var asks: [TestWeb.Reply]
  private var syncs: [TestWeb.Reply]
  private var stalled = 0
  private var watchers: [
    CheckedContinuation<Void, Never>
  ] = []

  init(
    asks: [TestWeb.Reply],
    syncs: [TestWeb.Reply]
  ) {
    self.asks = asks
    self.syncs = syncs
  }

  /// More answers, for later requests.
  func add(
    asks more: [TestWeb.Reply],
    syncs others: [TestWeb.Reply]
  ) {
    asks += more
    syncs += others
  }

  /// Waits until `count` requests hang.
  func wait(for count: Int) async {
    while stalled < count {
      await withCheckedContinuation {
        watchers.append($0)
      }
    }
  }

  func send(
    _ request: URLRequest
  ) async throws -> (Data, URLResponse) {
    let asking = request.url?
      .lastPathComponent == "refresh"
    if asking, !asks.isEmpty {
      return try asks.removeFirst().get()
    }
    if !asking, !syncs.isEmpty {
      return try syncs.removeFirst().get()
    }
    stalled += 1
    for watcher in watchers {
      watcher.resume()
    }
    watchers = []
    try await Task.sleep(for: .seconds(600))
    throw URLError(.timedOut)
  }
}
