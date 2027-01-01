import Foundation

extension Refresher {
  /// What `work` gives, tried again after
  /// each of `retries` while it fails.
  /// Not once the token is refused, or
  /// has changed (from `setup`).
  func retrying<Reply>(
    setup begun: Int,
    _ work: () async throws -> Reply
  ) async throws -> Reply {
    for wait in retries {
      do {
        return try await work()
      } catch Backend.Failure.refused {
        throw Backend.Failure.refused
      } catch {
        await pause(wait)
      }
      guard begun == setup else {
        throw CancellationError()
      }
    }
    return try await work()
  }
}
