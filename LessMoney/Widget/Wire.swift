import Foundation

/// Sends requests: `URLSession` in the app
/// and the widget, `NoNetwork` in UI
/// tests, fakes in unit tests.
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

/// A call to the backend (`backend/`,
/// `docs/BACKEND.md`): a POST with a JSON
/// body to the address the token was
/// saved for. The token goes only in the
/// Authorization header. The app
/// (`Backend`) and the widget
/// (`FeedFetch`) both send through it.
struct Wire {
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
  /// How long each call may take.
  var timeout = Self.timeout

  /// The answer to `body` posted to
  /// `path`, read as `kind`.
  func read<Reply: Decodable>(
    _ kind: Reply.Type,
    from path: String,
    body: Data
  ) async throws -> Reply {
    let data = try await post(
      path, body: body
    )
    do {
      return try JSONDecoder().decode(
        kind, from: data
      )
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
      timeoutInterval: timeout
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
