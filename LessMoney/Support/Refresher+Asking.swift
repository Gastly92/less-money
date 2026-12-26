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
  /// A `timed` one (a background wake,
  /// which iOS cancels when its time is
  /// up) stops everything when its task
  /// is cancelled: requests under way
  /// are cancelled, none begins, and
  /// what comes back anyway is dropped,
  /// so how the last refresh went stays
  /// as it was, with its warning about
  /// a bank that couldn't be asked. It
  /// waits for no one else's refresh.
  func refreshNow(
    in context: ModelContext,
    now: Date,
    waits rounds: [TimeInterval]? = nil,
    timed: Bool = false,
    synced: ((Date) -> Void)? = nil
  ) async {
    if session?.isCancelled == true,
      !timed {
      await session?.value
    }
    guard !asking else {
      await run(
        in: context, now: now, timed: timed
      )
      synced?(now)
      return
    }
    asking = true
    let job = Task {
      await askAndFollow(
        in: context,
        now: now,
        waits: rounds ?? waits,
        timed: timed,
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
    timed: Bool,
    synced: ((Date) -> Void)?
  ) async {
    // Out of time before it began.
    if timed, Task.isCancelled {
      return
    }
    let begun = setup
    let (ask, due) = await start(
      in: context,
      now: now,
      waits: rounds,
      timed: timed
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
        in: context, now: later, timed: timed
      )
      warn(
        after: ask, setup: begun, timed
      )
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
    waits rounds: [TimeInterval],
    timed: Bool
  ) async -> (Ask, [TimeInterval]) {
    let begun = setup
    let warned = defaults.bool(
      forKey: SyncResult.unaskedKey
    )
    forgetAsking()
    note(.asking)
    let first = Task {
      await run(
        in: context, now: now, timed: timed
      )
    }
    // In a task of its own, as the first
    // refresh is: if this one is
    // cancelled (the app left) with the
    // request sent, the backend may
    // have asked a bank, and its answer
    // is still wanted. Only a timed
    // one cancels both.
    let asking = Task {
      await askBanks(setup: begun)
    }
    let stop: @Sendable () -> Void = {
      if timed {
        first.cancel()
        asking.cancel()
      }
    }
    let ask =
      await withTaskCancellationHandler {
        await asking.value
      } onCancel: {
        stop()
      }
    let due = waitsDue(
      of: rounds, after: ask, now: now
    )
    // The banks have answered: until the
    // first refresh ends it says that
    // one is still going, then nothing,
    // whatever follows.
    note(.refreshing)
    await withTaskCancellationHandler {
      await first.value
    } onCancel: {
      stop()
    }
    if !due.isEmpty {
      note(.asked)
    }
    if timed, Task.isCancelled {
      // Stopped: the last result stands,
      // with the warning it had.
      defaults.set(
        warned,
        forKey: SyncResult.unaskedKey
      )
    }
    warn(after: ask, setup: begun, timed)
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
  /// were asked (with `setup`). Nothing
  /// after a `timed` refresh that was
  /// stopped: the last result on record
  /// isn't its own.
  private func warn(
    after ask: Ask,
    setup begun: Int,
    _ timed: Bool
  ) {
    let stopped = timed && Task.isCancelled
    if ask.failed, worked, begun == setup,
      !stopped {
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
  /// Nor does one whose task was
  /// cancelled (a timed refresh's),
  /// which sends nothing if that came
  /// before it began.
  private func askBanks(
    setup begun: Int
  ) async -> Ask {
    guard let backend, begun == setup,
      !Task.isCancelled
    else {
      return (false, false)
    }
    let reply = try? await backend
      .askBanks()
    guard begun == setup,
      !Task.isCancelled
    else {
      return (false, false)
    }
    guard let reply else {
      return (false, true)
    }
    return (reply.asked, reply.failed)
  }
}
