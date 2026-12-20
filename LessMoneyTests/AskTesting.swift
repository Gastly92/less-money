@testable import LessMoney
import XCTest

/// The pauses a refresh took, and what a
/// test does during each.
@MainActor
final class Pauses {
  private(set) var waits: [TimeInterval] = []
  /// What a test noted during them.
  var seen: [String?] = []
  var taps: [Task<Void, Never>] = []
  var during: (@MainActor () -> Void)?

  func pause(_ wait: TimeInterval) {
    waits.append(wait)
    during?()
  }
}

/// The backend's answers to a refresh on
/// demand, for tests.
enum AskWeb {
  /// The backend's answer when it asked a
  /// bank, or didn't.
  static func asked(
    _ asked: Bool
  ) throws -> TestWeb.Reply {
    try TestWeb.reply("""
      {"items": [{"item": "i0", \
      "asked": \(asked)}]}
      """)
  }

  /// The backend's answer when a bank
  /// couldn't be asked, with or without
  /// another that was.
  static func failed(
    asked: Bool = false
  ) throws -> TestWeb.Reply {
    try TestWeb.reply("""
      {"items": [{"item": "i0", \
      "asked": \(asked)}, {"item": "i1", \
      "error": "unavailable"}]}
      """)
  }

  static func synced()
    throws -> TestWeb.Reply {
    try TestWeb.sync([SyncPages.page()])
  }
}

/// A backend for tests of a refresh on
/// demand, where asking the banks and the
/// first refresh go out together, in
/// either order: answers `api/refresh`
/// with the next of `asks`, anything else
/// with the next of `syncs`.
actor RoutedWeb: Transport {
  private(set) var sent: [URLRequest] = []
  private var asks: [TestWeb.Reply]
  private var syncs: [TestWeb.Reply]

  init(
    asks: [TestWeb.Reply],
    syncs: [TestWeb.Reply]
  ) {
    self.asks = asks
    self.syncs = syncs
  }

  /// One answer about the banks, then
  /// these refreshes.
  init(
    _ ask: TestWeb.Reply,
    _ syncs: [TestWeb.Reply]
  ) {
    self.init(asks: [ask], syncs: syncs)
  }

  /// The requests sent to this path's
  /// last part ("refresh" or "sync").
  func requests(
    to path: String
  ) -> [URLRequest] {
    sent.filter {
      $0.url?.lastPathComponent == path
    }
  }

  func send(
    _ request: URLRequest
  ) throws -> (Data, URLResponse) {
    sent.append(request)
    let asking = request.url?
      .lastPathComponent == "refresh"
    let next = asking
      ? asks.first : syncs.first
    guard let next else {
      throw URLError(.badServerResponse)
    }
    if asking {
      asks.removeFirst()
    } else {
      syncs.removeFirst()
    }
    return try next.get()
  }
}
