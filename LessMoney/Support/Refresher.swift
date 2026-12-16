import Foundation
import SwiftData

/// Refreshes linked banks from the backend:
/// when the app opens or comes back, and
/// when asked. Keeps the app token
/// (`TokenStore`) with the address it was
/// saved for, and records how the last
/// refresh went in settings (`SyncResult`)
/// for the screens to show. One refresh
/// runs at a time, and one begun before
/// the token changed stores nothing.
@MainActor
final class Refresher {
  /// The most replies one refresh asks
  /// for. A run of pages still going after
  /// them is dropped, and the refresh
  /// counts as failed.
  static let rounds = 100

  let tokens: any TokenStore
  /// Where the backend's address and the
  /// last result are kept.
  let defaults: UserDefaults
  private let transport: any Transport
  /// Goes up each time the token is saved
  /// or removed.
  private var setup = 0
  /// The refresh under way, and the setup
  /// it began with.
  private var current:
    (job: Task<Void, Never>, setup: Int)?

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

  /// Keeps `token`, trimmed, with the
  /// https `address` it's for: the token
  /// only ever goes there. False if either
  /// is missing or the token couldn't be
  /// kept.
  func save(
    token: String,
    address: String
  ) -> Bool {
    let trimmed = token.trimmingCharacters(
      in: .whitespacesAndNewlines
    )
    guard !trimmed.isEmpty,
      let url = BankStatus.url(address)
    else {
      return false
    }
    setup += 1
    guard tokens.save(trimmed) else {
      return false
    }
    defaults.set(
      url.absoluteString,
      forKey: BankStatus.addressKey
    )
    return true
  }

  /// Forgets the token and how the last
  /// refresh went. What's stored stays.
  func removeToken() {
    setup += 1
    tokens.delete()
    defaults.removeObject(
      forKey: SyncResult.key
    )
  }

  /// Fetches and stores every linked bank's
  /// changes, once the backend's address
  /// and the token are set. Joins a refresh
  /// already under way, unless the token
  /// changed since it began: then it waits
  /// for it and starts afresh.
  func run(
    in context: ModelContext,
    now: Date
  ) async {
    while let running = current {
      await running.job.value
      if running.setup == setup {
        return
      }
    }
    let begun = setup
    let job = Task {
      await refresh(
        in: context, now: now, setup: begun
      )
      current = nil
    }
    current = (job, begun)
    await job.value
  }

  private func refresh(
    in context: ModelContext,
    now: Date,
    setup begun: Int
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
        backend,
        into: context,
        now: now,
        setup: begun
      )
    } catch Backend.Failure.refused {
      result = .refused
    } catch {
      result = .failed
    }
    guard begun == setup else {
      return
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

  /// Asks for pages until no bank's run
  /// goes on (or `rounds` replies). A
  /// reply that comes after the token
  /// changed is dropped.
  private func pull(
    _ backend: Backend,
    into context: ModelContext,
    now: Date,
    setup begun: Int
  ) async throws -> SyncResult {
    var staged = Syncing.Staged()
    var missed = false
    for _ in 0..<Self.rounds {
      let reply = try await backend.sync(
        cursors: Syncing.cursors(
          in: context, staged: staged
        )
      )
      guard begun == setup else {
        throw CancellationError()
      }
      let round = try Syncing.apply(
        reply,
        staged: &staged,
        in: context,
        now: now
      )
      missed = missed || round.missed
      if !round.more {
        return missed ? .failed : .done
      }
    }
    return .failed
  }
}
