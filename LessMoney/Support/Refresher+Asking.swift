import Foundation
import SwiftData

/// A refresh that also asks the banks for
/// their newest transactions (`POST
/// /api/refresh`): on a pull down on the
/// overview, on Refresh now and from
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
  /// by the time waited. A bank asked a
  /// little earlier, whose refreshes
  /// were cut short (the app left),
  /// gets the ones still due. Stops once
  /// a refresh fails or the token
  /// changes. A bank that couldn't be
  /// asked is recorded with each refresh
  /// that worked. Asked for again
  /// meanwhile, it only refreshes.
  /// `rounds` are the waits to use in
  /// place of `waits`, and `synced` is
  /// told the time of each refresh as it
  /// ends. A task that's cancelled (the
  /// app left) refreshes no more, even
  /// mid-wait. Asked for while one cut
  /// short is still ending (its first
  /// refresh under way), it waits for
  /// that, then starts afresh, so the
  /// refreshes still due aren't lost.
  func refreshNow(
    in context: ModelContext,
    now: Date,
    waits rounds: [TimeInterval]? = nil,
    synced: ((Date) -> Void)? = nil
  ) async {
    if session?.isCancelled == true {
      await session?.value
    }
    guard !asking else {
      await run(in: context, now: now)
      synced?(now)
      return
    }
    asking = true
    let job = Task {
      await askAndFollow(
        in: context,
        now: now,
        waits: rounds ?? waits,
        synced: synced
      )
      asking = false
      note(nil)
      session = nil
    }
    session = job
    await withTaskCancellationHandler {
      await job.value
    } onCancel: {
      job.cancel()
    }
  }

  /// A refresh on demand for a pull down:
  /// over once its first refresh is, so
  /// the spinner goes; the refreshes
  /// that follow run on their own.
  func pulled(
    in context: ModelContext,
    now: Date
  ) async {
    let (ends, each) = AsyncStream
      .makeStream(of: Void.self)
    Task {
      await refreshNow(
        in: context, now: now
      ) { _ in each.yield() }
      each.finish()
    }
    for await _ in ends {
      break
    }
  }

  /// What `refreshNow` does once it's the
  /// one asking.
  private func askAndFollow(
    in context: ModelContext,
    now: Date,
    waits rounds: [TimeInterval],
    synced: ((Date) -> Void)?
  ) async {
    let begun = setup
    let (ask, due) = await start(
      in: context, now: now, waits: rounds
    )
    synced?(now)
    var later = now
    for wait in due {
      guard begun == setup, worked,
        !Task.isCancelled
      else { return }
      await pause(wait)
      // The app's own pause ends early
      // when the task is cancelled.
      guard begun == setup,
        !Task.isCancelled
      else { return }
      later += wait
      await run(
        in: context,
        now: later,
        quietly: true
      )
      warn(after: ask, setup: begun)
      synced?(later)
    }
  }

  /// Asks the banks and runs the first
  /// refresh, both at once, noting where
  /// asking stands. Gives the banks'
  /// answer and the waits before the
  /// refreshes still due.
  private func start(
    in context: ModelContext,
    now: Date,
    waits rounds: [TimeInterval]
  ) async -> (Ask, [TimeInterval]) {
    let begun = setup
    forgetAsking()
    note(.asking)
    let first = Task {
      await run(
        in: context, now: now, quietly: true
      )
    }
    // In a task of its own, as the first
    // refresh is: if this one is
    // cancelled with the request sent,
    // the backend may have asked a
    // bank, and its answer is still
    // wanted.
    let asking = Task {
      await askBanks(setup: begun)
    }
    let ask = await asking.value
    let due = waitsDue(
      of: rounds, after: ask, now: now
    )
    // The banks have answered: until the
    // first refresh ends it says that
    // one is still going, then nothing,
    // whatever follows.
    note(.refreshing)
    await first.value
    if !due.isEmpty {
      note(.asked)
    }
    warn(after: ask, setup: begun)
    return (ask, due)
  }

  /// The waits before the refreshes still
  /// due: all of `rounds` when a bank was
  /// asked just now (noting when), or
  /// what's left of them since one last
  /// was. The backend asks a bank only
  /// once every few minutes, so a bank
  /// asked before the app left isn't
  /// asked again on coming back, though
  /// Plaid may still be fetching.
  private func waitsDue(
    of rounds: [TimeInterval],
    after ask: Ask,
    now: Date
  ) -> [TimeInterval] {
    let key = SyncResult.askedKey
    let time = now
      .timeIntervalSinceReferenceDate
    if ask.asked {
      defaults.set(time, forKey: key)
    }
    return SyncResult.waits(
      of: rounds,
      since: time
        - defaults.double(forKey: key)
    )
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

  /// Tries again while a call fails or a
  /// bank can't be reached, which the
  /// backend says in an answer that
  /// worked; `Asks` keeps what each try
  /// did. An answer
  /// that comes after the token changed
  /// (from `setup`) is dropped: it says
  /// nothing about the new one's banks.
  private func askBanks(
    setup begun: Int
  ) async -> Ask {
    guard let backend, begun == setup
    else {
      return (false, false)
    }
    var asks = Asks()
    try? await retrying(setup: begun) {
      let reply: AskReply
      do {
        reply = try await backend
          .askBanks()
      } catch {
        asks.lose()
        throw error
      }
      if asks.add(reply) {
        throw URLError(
          .resourceUnavailable
        )
      }
    }
    guard begun == setup else {
      return (false, false)
    }
    return (asks.asked, asks.failed)
  }
}
