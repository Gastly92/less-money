import Foundation
import SwiftData

/// A refresh on demand, which also asks
/// the banks for their newest transactions
/// (`POST /api/refresh`). Plaid fetches
/// them after it answers, so further
/// refreshes follow, `waits` apart.
extension Refresher {
  /// How asking the banks went: whether
  /// any was asked, and whether any
  /// couldn't be.
  private typealias Ask = (
    asked: Bool, failed: Bool
  )

  /// Asks the banks, then refreshes; if a
  /// bank was asked, refreshes again after
  /// each wait, with `now` moved on by the
  /// time waited. Stops once a refresh
  /// fails or the token changes. A bank
  /// that couldn't be asked is recorded
  /// with each refresh that worked. Asked
  /// for again meanwhile, it only
  /// refreshes.
  func refreshNow(
    in context: ModelContext,
    now: Date
  ) async {
    guard !asking else {
      await run(in: context, now: now)
      return
    }
    asking = true
    defer {
      asking = false
    }
    let begun = setup
    let ask = await askBanks(setup: begun)
    var later = now
    await sync(
      in: context,
      now: later,
      after: (ask, begun)
    )
    guard ask.asked else {
      return
    }
    for wait in waits {
      guard begun == setup, noteAsked()
      else {
        return
      }
      await pause(wait)
      guard begun == setup else {
        return
      }
      later += wait
      await sync(
        in: context,
        now: later,
        after: (ask, begun)
      )
    }
  }

  /// A refresh; if it worked and a bank
  /// couldn't be asked, says so, unless
  /// the token changed since the banks
  /// were asked (with `setup`).
  private func sync(
    in context: ModelContext,
    now: Date,
    after asked: (ask: Ask, setup: Int)
  ) async {
    await run(in: context, now: now)
    let worked = last == .done
      || last == .preparing
    if asked.ask.failed, worked,
      asked.setup == setup {
      defaults.set(
        true, forKey: SyncResult.unaskedKey
      )
    }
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

  private var last: SyncResult? {
    defaults.string(forKey: SyncResult.key)
      .flatMap(SyncResult.init(rawValue:))
  }

  /// Records that the banks were asked, if
  /// the last refresh worked; one still
  /// waiting on Plaid for a new bank keeps
  /// saying so. False if it failed.
  private func noteAsked() -> Bool {
    switch last {
    case .done:
      defaults.set(
        SyncResult.asked.rawValue,
        forKey: SyncResult.key
      )
      return true
    case .preparing:
      return true
    default:
      return false
    }
  }
}
