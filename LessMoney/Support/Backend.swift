import Foundation

/// Sends requests: `URLSession` in the app,
/// `NoNetwork` in UI tests, fakes in unit
/// tests.
protocol Transport: Sendable {
  func send(
    _ request: URLRequest
  ) async throws -> (Data, URLResponse)
}

extension URLSession: Transport {
  func send(
    _ request: URLRequest
  ) async throws -> (Data, URLResponse) {
    try await data(for: request)
  }
}

/// No network: UI tests refresh against
/// it, so a refresh fails at once, the same
/// way on every run.
struct NoNetwork: Transport {
  func send(
    _: URLRequest
  ) throws -> (Data, URLResponse) {
    throw URLError(.notConnectedToInternet)
  }
}

/// The app's backend (`backend/`,
/// `docs/BACKEND.md`): where it is, the app
/// token, the call that fetches each
/// linked bank's changes, and the one that
/// asks the banks for their newest. The
/// token goes only in the Authorization
/// header.
struct Backend {
  /// Why a call failed, apart from the
  /// network's own errors.
  enum Failure: Error, Equatable {
    /// The token wasn't accepted (401).
    case refused
    /// Any other answer but 200.
    case status(Int)
    /// An answer that can't be read.
    case unreadable
  }

  /// Long enough for a bank to answer
  /// through Plaid; Azure's first call
  /// after a quiet spell takes a few
  /// seconds too.
  static let timeout: TimeInterval = 30

  let address: URL
  let token: String
  let transport: any Transport

  /// One page of changes for every linked
  /// bank, after the given cursors (`POST
  /// /api/sync`).
  func sync(
    cursors: [String: String]
  ) async throws -> SyncReply {
    let body = try JSONEncoder().encode(
      ["cursors": cursors]
    )
    let data = try await post(
      "api/sync", body: body
    )
    do {
      return try JSONDecoder().decode(
        SyncReply.self, from: data
      )
    } catch {
      throw Failure.unreadable
    }
  }

  /// Asks every linked bank for its newest
  /// transactions (`POST /api/refresh`).
  /// True if any was asked: the backend
  /// leaves out a bank asked a few minutes
  /// ago.
  func askBanks() async throws -> Bool {
    let data = try await post(
      "api/refresh", body: Data("{}".utf8)
    )
    do {
      return try JSONDecoder().decode(
        AskReply.self, from: data
      ).asked
    } catch {
      throw Failure.unreadable
    }
  }

  private func post(
    _ path: String,
    body: Data
  ) async throws -> Data {
    var request = URLRequest(
      url: address.appending(path: path),
      timeoutInterval: Self.timeout
    )
    request.httpMethod = "POST"
    request.httpBody = body
    request.setValue(
      "Bearer \(token)",
      forHTTPHeaderField: "Authorization"
    )
    request.setValue(
      "application/json",
      forHTTPHeaderField: "Content-Type"
    )
    let (data, response) =
      try await transport.send(request)
    guard let http = response
      as? HTTPURLResponse
    else {
      throw Failure.unreadable
    }
    switch http.statusCode {
    case 200:
      return data
    case 401:
      throw Failure.refused
    default:
      throw Failure.status(http.statusCode)
    }
  }
}
