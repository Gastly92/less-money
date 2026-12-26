import Foundation
import SwiftData

/// Refreshes linked banks from the
/// backend: when the app opens or comes
/// back (what Plaid has), and when
/// asked (asking the banks too). Keeps
/// the app token
/// (`TokenStore`) and the address it was
/// saved for as one record (`Pairing`),
/// and records how the last
/// refresh went in settings (`SyncResult`)
/// for the screens to show. One refresh
/// runs at a time, and one begun before
/// the token changed stores nothing. A
/// `timed` refresh (a background wake's)
/// stops with the task that asked for
/// it, requests included, and then
/// stores and records nothing more.
/// Asking the banks themselves is in
/// `Refresher+Asking.swift`.
@MainActor
final class Refresher {
  /// The most replies one refresh asks
  /// for. A run of pages still going after
  /// them is dropped, and the refresh
  /// counts as failed.
  static let rounds = 100
  /// After the banks were asked for their
  /// newest transactions: how many seconds
  /// to wait before each further refresh.
  /// Plaid fetches them after it answers,
  /// most within a minute.
  static let waits: [TimeInterval] = [
    5, 10, 15, 30,
  ]

  /// Waits this many seconds.
  typealias Pause =
    @Sendable (TimeInterval) async -> Void

  let tokens: any TokenStore
  /// Where the last result is kept.
  let defaults: UserDefaults
  private let transport: any Transport
  let waits: [TimeInterval]
  let pause: Pause
  /// Whether a refresh that asks the banks
  /// is under way.
  var asking = false
  /// That refresh's work. Cancelled when
  /// the task that began it is.
  var session: Task<Void, Never>?
  /// Goes up each time the token is saved
  /// or removed.
  private(set) var setup = 0
  /// A refresh under way, the setup it
  /// began with, and whether a timed
  /// caller began it.
  private struct Running {
    let job: Task<Void, Never>
    let setup: Int
    let timed: Bool
  }

  /// The refresh under way.
  private var current: Running?

  init(
    tokens: any TokenStore,
    defaults: UserDefaults,
    transport: any Transport,
    waits: [TimeInterval] = Refresher.waits,
    pause: @escaping Pause = {
      try? await Task.sleep(
        for: .seconds($0)
      )
    }
  ) {
    self.tokens = tokens
    self.defaults = defaults
    self.transport = transport
    self.waits = waits
    self.pause = pause
    // No refresh on demand is under way
    // yet: a phase left by an app that
    // was closed mid-ask is stale.
    defaults.removeObject(
      forKey: AskPhase.key
    )
    // A token saved before 0.7.5 has no
    // ID yet.
    let key = WidgetFeed.setupKey
    if pairing != nil,
      defaults.string(forKey: key) == nil {
      name(saved: true)
    }
  }

  /// Gives the saved token a new made-up
  /// ID, or none without one: what the
  /// widget fetched for another token is
  /// then never shown (`WidgetFeed.fits`).
  private func name(saved: Bool) {
    defaults.set(
      saved ? UUID().uuidString : nil,
      forKey: WidgetFeed.setupKey
    )
  }

  /// The saved token and its address, read
  /// as one record; nil without both.
  var pairing: Pairing? {
    tokens.read().flatMap(
      Pairing.init(record:)
    )
  }

  /// The backend the saved token is for.
  var backend: Backend? {
    pairing.map {
      Backend(
        address: $0.address,
        token: $0.token,
        transport: transport
      )
    }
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
    defaults.removeObject(
      forKey: SyncResult.askedKey
    )
    let saved = tokens.save(
      Pairing(address: url, token: trimmed)
        .record
    )
    name(saved: saved)
    return saved
  }

  /// Forgets the token and how the last
  /// refresh went. What's stored stays.
  func removeToken() {
    setup += 1
    tokens.delete()
    name(saved: false)
    defaults.removeObject(
      forKey: SyncResult.key
    )
    forgetAsking()
    defaults.removeObject(
      forKey: SyncResult.askedKey
    )
  }

  /// Forgets what a refresh on demand
  /// noted about asking the banks.
  func forgetAsking() {
    defaults.removeObject(
      forKey: SyncResult.unaskedKey
    )
    defaults.removeObject(
      forKey: AskPhase.key
    )
  }

  /// Fetches and stores every linked bank's
  /// changes, once the backend's address
  /// and the token are set. Joins a refresh
  /// already under way, unless the token
  /// changed since it began, or it was
  /// stopped: then it waits for it and
  /// starts afresh. A `timed` one stops
  /// the refresh it began when its own
  /// task is cancelled, and begins none
  /// once it is; one that another caller
  /// began it leaves to that caller,
  /// neither waiting for it nor
  /// stopping it.
  func run(
    in context: ModelContext,
    now: Date,
    timed: Bool = false
  ) async {
    while let running = current {
      if timed, !running.timed {
        return
      }
      let joined = running.job
      await wait(for: joined, timed)
      if running.setup == setup,
        !joined.isCancelled {
        return
      }
    }
    if timed, Task.isCancelled {
      return
    }
    let begun = setup
    let job = Task {
      await refresh(
        in: context, now: now, setup: begun
      )
      current = nil
    }
    current = Running(
      job: job, setup: begun, timed: timed
    )
    await wait(for: job, timed)
  }

  /// Waits for `job`. If this task is
  /// cancelled meanwhile and it's
  /// `timed`, `job` (a timed caller's
  /// own) is cancelled too, at once.
  private func wait(
    for job: Task<Void, Never>,
    _ timed: Bool
  ) async {
    await withTaskCancellationHandler {
      await job.value
    } onCancel: {
      if timed {
        job.cancel()
      }
    }
  }

  private func refresh(
    in context: ModelContext,
    now: Date,
    setup begun: Int
  ) async {
    guard let backend else {
      return
    }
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
    // Only a timed refresh's job is ever
    // cancelled: stopped, it says
    // nothing new, whatever came back.
    guard begun == setup,
      !Task.isCancelled
    else {
      return
    }
    defaults.set(
      result.rawValue,
      forKey: SyncResult.key
    )
    // What a refresh on demand noted
    // about asking the banks stays while
    // it runs; any other refresh forgets
    // it.
    if !asking {
      forgetAsking()
    }
    if result == .done {
      defaults.set(
        now.timeIntervalSinceReferenceDate,
        forKey: SyncResult.doneKey
      )
    }
    if result != .failed,
      result != .refused {
      defaults.set(
        now.timeIntervalSinceReferenceDate,
        forKey: SyncResult.timeKey
      )
    }
  }

  /// Asks for pages until no bank's run
  /// goes on (or `rounds` replies). A
  /// reply that comes after the token
  /// changed, or after the refresh was
  /// stopped, is dropped, and none is
  /// asked for once it's stopped.
  private func pull(
    _ backend: Backend,
    into context: ModelContext,
    now: Date,
    setup begun: Int
  ) async throws -> SyncResult {
    var staged = Syncing.Staged()
    var missed = false
    var preparing = false
    for _ in 0..<Self.rounds {
      try Task.checkCancellation()
      let reply = try await backend.sync(
        cursors: Syncing.cursors(
          in: context, staged: staged
        )
      )
      guard begun == setup,
        !Task.isCancelled
      else {
        throw CancellationError()
      }
      let round = try Syncing.apply(
        reply,
        staged: &staged,
        in: context,
        now: now
      )
      missed = missed || round.missed
      preparing = preparing
        || round.preparing
      if !round.more {
        return missed ? .failed
          : preparing ? .preparing : .done
      }
    }
    return .failed
  }
}
