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
  /// once the refreshes worked. Asked for
  /// again meanwhile, it only refreshes.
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
    let ask = await askBanks()
    await run(in: context, now: now)
    if ask.asked {
      await follow(
        in: context, now: now, setup: begun
      )
    }
    if ask.failed, begun == setup {
      noteUnasked()
    }
  }

  /// The refreshes after the banks were
  /// asked, one after each wait.
  private func follow(
    in context: ModelContext,
    now: Date,
    setup begun: Int
  ) async {
    var later = now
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
      await run(in: context, now: later)
    }
  }

  /// A call that fails counts as a bank
  /// that couldn't be asked.
  private func askBanks() async -> Ask {
    guard let backend else {
      return (false, false)
    }
    guard let reply = try? await backend
      .askBanks()
    else {
      return (false, true)
    }
    return (reply.asked, reply.failed)
  }

  private var last: SyncResult? {
    defaults.string(forKey: SyncResult.key)
      .flatMap(SyncResult.init(rawValue:))
  }

  private func note(_ result: SyncResult) {
    defaults.set(
      result.rawValue,
      forKey: SyncResult.key
    )
  }

  /// Records that the banks were asked, if
  /// the last refresh worked; one still
  /// waiting on Plaid for a new bank keeps
  /// saying so. False if it failed.
  private func noteAsked() -> Bool {
    switch last {
    case .done:
      note(.asked)
      return true
    case .preparing:
      return true
    default:
      return false
    }
  }

  /// Records that a bank couldn't be
  /// asked, if the last refresh worked.
  private func noteUnasked() {
    if last == .done {
      note(.unasked)
    }
  }
}
