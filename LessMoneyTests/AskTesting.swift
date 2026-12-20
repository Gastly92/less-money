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
