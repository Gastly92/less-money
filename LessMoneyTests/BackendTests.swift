@testable import LessMoney
import XCTest

/// Calling the backend: what's sent, and
/// how each answer reads.
final class BackendTests: XCTestCase {
  /// An answer, and the failure it reads
  /// as.
  private typealias Case = (
    TestWeb.Reply, Backend.Failure
  )

  private func backend(
    _ web: any Transport
  ) throws -> Backend {
    try Backend(
      address: XCTUnwrap(
        URL(string: "https://api.example")
      ),
      token: "test-token",
      transport: web
    )
  }

  /// A POST with the token in its header
  /// and the cursors in its body, never in
  /// the address.
  func testSyncSendsCursors() async throws {
    let web = try TestWeb([
      TestWeb.sync([SyncPages.page()]),
    ])
    let reply = try await backend(web)
      .sync(cursors: ["i0": "c0"])
    XCTAssertEqual(
      reply.items.map(\.item), ["i0"]
    )
    let sent = await web.sent
    let request = try XCTUnwrap(sent.first)
    XCTAssertEqual(
      request.httpMethod, "POST"
    )
    XCTAssertEqual(
      request.url?.absoluteString,
      "https://api.example/api/sync"
    )
    XCTAssertEqual(
      request.value(
        forHTTPHeaderField: "Authorization"
      ),
      "Bearer test-token"
    )
    XCTAssertEqual(
      request.value(
        forHTTPHeaderField: "Content-Type"
      ),
      "application/json"
    )
    XCTAssertEqual(
      request.timeoutInterval,
      Wire.timeout
    )
    let body = try JSONSerialization
      .jsonObject(
        with: XCTUnwrap(request.httpBody)
      ) as? [String: [String: String]]
    XCTAssertEqual(
      body, ["cursors": ["i0": "c0"]]
    )
  }

  /// Asking the banks: a POST with an
  /// empty body; whether any was asked,
  /// and whether any couldn't be.
  func testAskBanks() async throws {
    let answers: [(String, [Bool])] = [
      (
        """
        {"items": [{"item": "i0", \
        "asked": false}, {"item": "i1", \
        "asked": true}]}
        """,
        [true, false]
      ),
      (
        """
        {"items": [{"item": "i0", \
        "asked": false}, {"item": "i1", \
        "error": "unavailable"}]}
        """,
        [false, true]
      ),
      (#"{"items": []}"#, [false, false]),
    ]
    for (body, expected) in answers {
      let web = try TestWeb([
        TestWeb.reply(body),
      ])
      let reply = try await backend(web)
        .askBanks()
      var asks = Asks()
      _ = asks.add(reply)
      XCTAssertEqual(
        [asks.asked, asks.failed],
        expected
      )
      let sent = await web.sent
      XCTAssertEqual(
        sent.first?.url?.absoluteString,
        "https://api.example/api/refresh"
      )
      XCTAssertEqual(
        sent.first?.httpBody,
        Data("{}".utf8)
      )
    }
  }

  /// An answer without the banks can't be
  /// read.
  func testAskBanksUnreadable()
    async throws {
    let web = try TestWeb([
      TestWeb.reply("{}"),
    ])
    do {
      _ = try await backend(web).askBanks()
      XCTFail("No error")
    } catch {
      XCTAssertEqual(
        error as? Backend.Failure,
        .unreadable
      )
    }
  }

  /// Each answer but 200 is a failure.
  func testFailures() async throws {
    let answers: [Case] = try [
      (
        TestWeb.reply("{}", status: 401),
        .refused
      ),
      (
        TestWeb.reply("{}", status: 503),
        .status(503)
      ),
      (TestWeb.reply("{"), .unreadable),
      (
        .success((Data(), URLResponse())),
        .unreadable
      ),
    ]
    for (answer, expected) in answers {
      let web = TestWeb([answer])
      do {
        _ = try await backend(web)
          .sync(cursors: [:])
        XCTFail("No \(expected)")
      } catch {
        XCTAssertEqual(
          error as? Backend.Failure,
          expected
        )
      }
    }
  }

  /// The network's own errors pass
  /// through.
  func testNoNetwork() async throws {
    let none = try backend(NoNetwork())
    do {
      _ = try await none.sync(cursors: [:])
      XCTFail("No error")
    } catch {
      XCTAssertEqual(
        (error as? URLError)?.code,
        .notConnectedToInternet
      )
    }
  }

  /// The app's transport is URLSession's
  /// (read here from a file, no network).
  func testURLSessionSends() async throws {
    let file = URL.temporaryDirectory
      .appending(path: UUID().uuidString)
    try Data("hi".utf8).write(to: file)
    defer {
      try? FileManager.default
        .removeItem(at: file)
    }
    let (data, _) = try await URLSession
      .shared
      .send(URLRequest(url: file))
    XCTAssertEqual(data, Data("hi".utf8))
  }
}
