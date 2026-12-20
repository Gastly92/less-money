import Foundation
import SwiftData

/// A refresh that also asks the banks for
/// their newest transactions (`POST
/// /api/refresh`): when the app opens or
/// comes back, on Refresh now and from
/// the widget's button. Plaid fetches
/// them after it answers, so further
/// refreshes follow, `waits` apart.
extension Refresher {
  /// How asking the banks went: whether
  /// any was asked, and whether any
  /// couldn't be.
  private typealias Ask = (
    asked: Bool, failed: Bool
  )

  /// Whether the last refresh worked.
  private var worked: Bool {
    let last = defaults
      .string(forKey: SyncResult.key)
      .flatMap(SyncResult.init(rawValue:))
    return last == .done
      || last == .preparing
  }

  /// Asks the banks and refreshes, both
  /// at once, saying so from the start
  /// and until the banks answer; if a
  /// bank was asked, refreshes again
  /// after each wait, with `now` moved on
  /// by the time waited. Stops once a
  /// refresh fails or the token changes.
  /// A bank that couldn't be asked is
  /// recorded with each refresh that
  /// worked. Asked for again meanwhile,
  /// it only refreshes. `rounds` are the
  /// waits to use in place of `waits`,
  /// and `synced` is told the time of
  /// each refresh as it ends. A task
  /// that's cancelled (the app left)
  /// stops before the next wait.
  func refreshNow(
    in context: ModelContext,
    now: Date,
    waits rounds: [TimeInterval]? = nil,
    synced: ((Date) -> Void)? = nil
  ) async {
    guard !asking else {
      await run(in: context, now: now)
      synced?(now)
      return
    }
    asking = true
    defer {
      asking = false
      note(nil)
    }
    let begun = setup
    let ask = await start(
      in: context, now: now, setup: begun
    )
    synced?(now)
    guard ask.asked else {
      return
    }
    var later = now
    for wait in rounds ?? waits {
      guard begun == setup, worked,
        !Task.isCancelled
      else { return }
      await pause(wait)
      guard begun == setup else {
        return
      }
      later += wait
      await run(in: context, now: later)
      warn(after: ask, setup: begun)
      synced?(later)
    }
  }

  /// Asks the banks and runs the first
  /// refresh, both at once, noting where
  /// asking stands.
  private func start(
    in context: ModelContext,
    now: Date,
    setup begun: Int
  ) async -> Ask {
    forgetAsking()
    note(.asking)
    let first = Task {
      await run(in: context, now: now)
    }
    let ask = await askBanks(setup: begun)
    // The banks' answer shows as soon as
    // it comes, however long the first
    // refresh takes.
    note(ask.asked ? .asked : nil)
    await first.value
    warn(after: ask, setup: begun)
    return ask
  }

  /// Says a bank couldn't be asked, if
  /// the last refresh worked and the
  /// token hasn't changed since the banks
  /// were asked (with `setup`).
  private func warn(
    after ask: Ask,
    setup begun: Int
  ) {
    if ask.failed, worked, begun == setup {
      defaults.set(
        true, forKey: SyncResult.unaskedKey
      )
    }
  }

  /// Records where asking the banks
  /// stands, or that it's over.
  private func note(_ phase: AskPhase?) {
    defaults.set(
      phase?.rawValue,
      forKey: AskPhase.key
    )
  }

  /// A call that fails counts as a bank
  /// that couldn't be asked. An answer
  /// that comes after the token changed
  /// (from `setup`) is dropped: it says
  /// nothing about the new one's banks.
  private func askBanks(
    setup begun: Int
  ) async -> Ask {
    guard let backend else {
      return (false, false)
    }
    let reply = try? await backend
      .askBanks()
    guard begun == setup else {
      return (false, false)
    }
    guard let reply else {
      return (false, true)
    }
    return (reply.asked, reply.failed)
  }
}
