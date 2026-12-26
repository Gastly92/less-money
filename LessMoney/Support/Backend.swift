import Foundation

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
/// asks the banks for their newest. Sent
/// through `Wire`.
struct Backend {
  typealias Failure = Wire.Failure

  let address: URL
  let token: String
  let transport: any Transport

  private var wire: Wire {
    Wire(
      address: address,
      token: token,
      transport: transport
    )
  }

  /// One page of changes for every linked
  /// bank, after the given cursors (`POST
  /// /api/sync`).
  func sync(
    cursors: [String: String]
  ) async throws -> SyncReply {
    let body = try JSONEncoder().encode(
      ["cursors": cursors]
    )
    return try await wire.read(
      SyncReply.self,
      from: "api/sync",
      body: body
    )
  }

  /// Asks every linked bank for its newest
  /// transactions (`POST /api/refresh`).
  /// The backend leaves out a bank asked
  /// a few minutes ago.
  func askBanks() async throws -> AskReply {
    try await wire.read(
      AskReply.self,
      from: "api/refresh",
      body: Data("{}".utf8)
    )
  }
}
