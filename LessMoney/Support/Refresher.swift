import Foundation
import SwiftData

/// Refreshes linked banks from the backend:
/// when the app opens or comes back, and
/// when asked. Keeps the app token
/// (`TokenStore`), and records how the last
/// refresh went in settings (`SyncResult`)
/// for the screens to show.
@MainActor
final class Refresher {
  /// The most replies one refresh asks
  /// for. A bank with more pages carries on
  /// next time.
  static let rounds = 20

  let tokens: any TokenStore
  /// Where the backend's address and the
  /// last result are kept.
  let defaults: UserDefaults
  private let transport: any Transport

  init(
    tokens: any TokenStore,
    defaults: UserDefaults,
    transport: any Transport
  ) {
    self.tokens = tokens
    self.defaults = defaults
    self.transport = transport
  }

  var hasToken: Bool {
    tokens.read() != nil
  }

  /// Keeps `token`, trimmed. False if it's
  /// empty or couldn't be kept.
  func save(token: String) -> Bool {
    let trimmed = token.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    return !trimmed.isEmpty
      && tokens.save(trimmed)
  }

  /// Forgets the token and how the last
  /// refresh went. What's stored stays.
  func removeToken() {
    tokens.delete()
    defaults.removeObject(
      forKey: SyncResult.key
    )
  }

  /// Fetches and stores every linked bank's
  /// changes, once the backend's address
  /// and the token are set.
  func run(
    in context: ModelContext,
    now: Date
  ) async {
    let typed = defaults.string(
      forKey: BankStatus.addressKey
    ) ?? ""
    guard let url = BankStatus.url(typed),
      let token = tokens.read()
    else {
      return
    }
    let backend = Backend(
      address: url,
      token: token,
      transport: transport
    )
    let result: SyncResult
    do {
      result = try await pull(
        backend, into: context, now: now
      )
    } catch Backend.Failure.refused {
      result = .refused
    } catch {
      result = .failed
    }
    defaults.set(
      result.rawValue,
      forKey: SyncResult.key
    )
    if result == .done {
      defaults.set(
        now.timeIntervalSinceReferenceDate,
        forKey: SyncResult.timeKey
      )
    }
  }

  /// Asks for pages until no bank has more
  /// (or `rounds` replies), storing each
  /// before asking for the next.
  private func pull(
    _ backend: Backend,
    into context: ModelContext,
    now: Date
  ) async throws -> SyncResult {
    var missed = false
    for _ in 0..<Self.rounds {
      let reply = try await backend.sync(
        cursors: Syncing.cursors(in: context)
      )
      let round = try Syncing.apply(
        reply, in: context, now: now
      )
      missed = missed || round.missed
      guard round.more else {
        break
      }
    }
    return missed ? .failed : .done
  }
}
