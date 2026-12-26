import BackgroundTasks
@testable import LessMoney
import SwiftData
import XCTest

extension UserDefaults {
  /// The setting `AskPhase.key` names,
  /// as a property, so a test can watch
  /// it change.
  @objc dynamic var bankAsk: String? {
    string(forKey: AskPhase.key)
  }
}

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
/// hangs, whatever happens to its task,
/// until a test answers it.
actor StallWeb: Transport {
  private typealias Held = (
    path: String,
    answer: CheckedContinuation<
      TestWeb.Reply, Never
    >
  )

  private var asks: [TestWeb.Reply]
  private var syncs: [TestWeb.Reply]
  private var held: [Held] = []
  /// How many requests have hung.
  private var stalled = 0
  private var watchers: [
    CheckedContinuation<Void, Never>
  ] = []

  init(
    asks: [TestWeb.Reply] = [],
    syncs: [TestWeb.Reply] = []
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

  /// Waits until `count` requests have
  /// hung, answered since or not.
  func wait(for count: Int) async {
    while stalled < count {
      await withCheckedContinuation {
        watchers.append($0)
      }
    }
  }

  /// Answers the oldest request still
  /// hanging to this path's last part
  /// ("refresh" or "sync").
  func answer(
    _ path: String,
    with reply: TestWeb.Reply
  ) {
    let index = held.firstIndex {
      $0.path == path
    }
    if let index {
      held.remove(at: index)
        .answer.resume(returning: reply)
    }
  }

  func send(
    _ request: URLRequest
  ) async throws -> (Data, URLResponse) {
    let path = request.url?
      .lastPathComponent ?? ""
    let asking = path == "refresh"
    if asking, !asks.isEmpty {
      return try asks.removeFirst().get()
    }
    if !asking, !syncs.isEmpty {
      return try syncs.removeFirst().get()
    }
    let reply: TestWeb.Reply =
      await withCheckedContinuation {
        held.append((path, $0))
        stalled += 1
        for watcher in watchers {
          watcher.resume()
        }
        watchers = []
      }
    return try reply.get()
  }
}

/// A pause for tests that lasts until
/// its task is cancelled, and tells a
/// test it began.
actor LongPause {
  private var begun = 0
  private var watchers: [
    CheckedContinuation<Void, Never>
  ] = []

  func pause() async {
    begun += 1
    for watcher in watchers {
      watcher.resume()
    }
    watchers = []
    try? await Task.sleep(for: .seconds(600))
  }

  /// Waits until a pause began.
  func wait() async {
    while begun == 0 {
      await withCheckedContinuation {
        watchers.append($0)
      }
    }
  }
}

/// What the wake tests share: settings
/// with the widget on, a feed file, the
/// scheduler, and wakes built on them.
@MainActor
final class WakeRig: SyncTesting {
  let defaults = UserDefaults(
    suiteName: "wake.\(UUID())"
  ) ?? .standard
  let wakes = FakeWakes()
  /// A new file for each test.
  let file = FeedFile(
    url: .temporaryDirectory
      .appending(path: UUID().uuidString)
  )

  /// When the wakes asked for may begin.
  var begins: [Date?] {
    wakes.asked.map(\.earliestBeginDate)
  }

  /// How the last refresh went.
  var result: String? {
    defaults.string(forKey: SyncResult.key)
  }

  func refresher(
    _ web: any Transport,
    record: String? =
      "https://x.example\nt0",
    pause: Refresher.Pause? = nil
  ) -> Refresher {
    defaults.set(
      true, forKey: WidgetFeed.onKey
    )
    return Refresher(
      tokens: MemoryTokens(record),
      defaults: defaults,
      transport: web,
      waits: [0.001, 0.001, 0.001],
      pause: pause ?? { _ in
        await Task.yield()
      }
    )
  }

  /// What the widget fetched itself, a
  /// new file for each test.
  let fetches = FetchFile(
    url: .temporaryDirectory
      .appending(path: UUID().uuidString)
  )

  func wake(
    _ web: any Transport,
    pause: Refresher.Pause? = nil
  ) throws -> Wake {
    try Wake(
      refresh: WidgetRefresh(
        refresher: refresher(
          web, pause: pause
        ),
        writer: FeedWriter(
          store: file, fetches: fetches
        ),
        defaults: defaults,
        context: context()
      ),
      scheduler: wakes
    )
  }

  /// One bank's page with a transaction.
  func page(
    _ entry: String,
    cursor: String
  ) throws -> TestWeb.Reply {
    try TestWeb.sync([
      SyncPages.page(
        accounts: [SyncPages.account("a0")],
        added: [SyncPages.entry(entry)],
        cursor: cursor
      ),
    ])
  }
}
