import Foundation
import SwiftData

/// A refresh on demand, which also asks
/// the banks for their newest transactions
/// (`POST /api/refresh`). Plaid fetches
/// them after it answers, so further
/// refreshes follow, `waits` apart.
extension Refresher {
  /// Asks the banks, then refreshes; if a
  /// bank was asked, refreshes again after
  /// each wait, with `now` moved on by the
  /// time waited. Stops once a refresh
  /// fails or the token changes. Asked for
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
    let asked = await askBanks()
    await run(in: context, now: now)
    guard asked else {
      return
    }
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

  /// Whether a bank was asked. A failed
  /// call counts as none: the refresh
  /// that follows says what's wrong.
  private func askBanks() async -> Bool {
    guard let backend else {
      return false
    }
    let asked = try? await backend
      .askBanks()
    return asked ?? false
  }

  /// Records that the banks were asked, if
  /// the last refresh worked. False if it
  /// didn't.
  private func noteAsked() -> Bool {
    let last = defaults.string(
      forKey: SyncResult.key
    )
    guard last == SyncResult.done.rawValue
    else {
      return false
    }
    defaults.set(
      SyncResult.asked.rawValue,
      forKey: SyncResult.key
    )
    return true
  }
}
