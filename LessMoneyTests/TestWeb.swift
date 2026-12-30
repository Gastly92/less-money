@testable import LessMoney
import XCTest

/// A backend for tests: answers each request
/// with the next reply given, and records
/// what was sent.
actor TestWeb: Transport {
  typealias Reply = Result<
    (Data, URLResponse), any Error
  >

  private(set) var sent: [URLRequest] = []
  private var replies: [Reply]

  init(_ replies: [Reply]) {
    self.replies = replies
  }

  func send(
    _ request: URLRequest
  ) throws -> (Data, URLResponse) {
    sent.append(request)
    guard !replies.isEmpty else {
      throw URLError(.badServerResponse)
    }
    return try replies.removeFirst().get()
  }

  /// An answer with this status and body.
  static func reply(
    _ body: String,
    status: Int = 200
  ) throws -> Reply {
    let url = try XCTUnwrap(
      URL(string: "https://test.example")
    )
    let response = try XCTUnwrap(
      HTTPURLResponse(
        url: url,
        statusCode: status,
        httpVersion: nil,
        headerFields: nil
      )
    )
    let data = Data(body.utf8)
    return .success((data, response))
  }

  /// A sync reply of these bank pages
  /// (`SyncPages`).
  static func sync(
    _ pages: [[String: Any]]
  ) throws -> Reply {
    let data = try JSONSerialization.data(
      withJSONObject: ["items": pages]
    )
    return try reply(
      String(bytes: data, encoding: .utf8)
        ?? ""
    )
  }
}

/// A backend for tests whose answers wait
/// until a test gives them, so requests can
/// finish in any order, or after the token
/// changed.
actor HeldWeb: Transport {
  private(set) var sent: [URLRequest] = []
  private var held: [
    CheckedContinuation<TestWeb.Reply, Never>
  ] = []
  private var watchers: [
    CheckedContinuation<Void, Never>
  ] = []

  func send(
    _ request: URLRequest
  ) async throws -> (Data, URLResponse) {
    sent.append(request)
    let reply: TestWeb.Reply =
      await withCheckedContinuation {
        held.append($0)
        for watcher in watchers {
          watcher.resume()
        }
        watchers = []
      }
    return try reply.get()
  }

  /// Waits until `count` requests came.
  func wait(for count: Int) async {
    while held.count < count {
      await withCheckedContinuation {
        watchers.append($0)
      }
    }
  }

  /// Answers request `index` (counted from
  /// 0, in the order sent).
  func answer(
    _ index: Int,
    with reply: TestWeb.Reply
  ) {
    held[index].resume(returning: reply)
  }
}

/// Bank pages as the backend sends them,
/// with made-up IDs.
enum SyncPages {
  static func account(
    _ id: String,
    kind: String = "checking",
    balance: String? = "100.50",
    currency: String? = "USD"
  ) -> [String: Any] {
    [
      "id": id,
      "name": "Account \(id)",
      "kind": kind,
      "balance": orNull(balance),
      "currency": orNull(currency),
    ]
  }

  static func entry(
    _ id: String,
    account: String = "a0",
    amount: String = "-12.50",
    date: String = "2026-01-14",
    pending: Bool = false,
    replaces: String? = nil,
    currency: String? = "USD",
    category: String? = nil,
    detail: String? = nil
  ) -> [String: Any] {
    [
      "id": id,
      "account": account,
      "payee": "Payee \(id)",
      "amount": amount,
      "currency": orNull(currency),
      "date": date,
      "pending": pending,
      "replaces": orNull(replaces),
      "category": orNull(category),
      "detail": orNull(detail),
    ]
  }

  static func page(
    _ item: String = "i0",
    accounts: [[String: Any]] = [],
    added: [[String: Any]] = [],
    modified: [[String: Any]] = [],
    removed: [String] = [],
    cursor: String = "c1",
    more: Bool = false,
    preparing: Bool = false,
    taxonomy: String = "v2",
    complete: Bool = true
  ) -> [String: Any] {
    [
      "item": item,
      "accounts": accounts,
      "added": added,
      "modified": modified,
      "removed": removed,
      "cursor": cursor,
      "more": more,
      "preparing": preparing,
      "taxonomy": taxonomy,
      "complete": complete,
    ]
  }

  /// A page with only an error.
  static func failed(
    _ item: String,
    _ error: String
  ) -> [String: Any] {
    ["item": item, "error": error]
  }

  /// `value`, or JSON's null.
  private static func orNull(
    _ value: String?
  ) -> Any {
    guard let value else {
      return NSNull()
    }
    return value
  }

  /// `pages` as a decoded reply.
  static func reply(
    _ pages: [[String: Any]]
  ) throws -> SyncReply {
    let data = try JSONSerialization.data(
      withJSONObject: ["items": pages]
    )
    return try JSONDecoder().decode(
      SyncReply.self, from: data
    )
  }
}
