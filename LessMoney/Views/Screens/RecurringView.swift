import SwiftData
import SwiftUI

/// Bills, subscriptions and pay that repeat
/// (`Recurring`): what's expected in the
/// next 30 days, everything that repeats
/// with when it last came and is next
/// expected, and what may have stopped: all
/// the app knows is that no newer one is
/// saved. A warning shows first when a
/// bank's transactions may be missing.
struct RecurringView: View {
  private static let day:
    Date.FormatStyle = .dateTime
      .month().day()
  private static let dated:
    Date.FormatStyle = day.year()

  @Environment(\.now)
  private var now
  @Query private var entries: [Entry]
  /// How the last refresh went.
  private let defaults: UserDefaults

  init(defaults: UserDefaults) {
    self.defaults = defaults
  }

  var body: some View {
    let found = Recurring(
      entries: entries, now: now
    )
    let isEmpty = found.active.isEmpty
      && found.stopped.isEmpty
    List {
      BankNotice(defaults: defaults)
      if !found.upcoming.isEmpty {
        upcoming(found.upcoming)
      }
      if !found.active.isEmpty {
        active(found.active)
      }
      if !found.stopped.isEmpty {
        stopped(found.stopped)
      }
    }
    .overlay {
      if isEmpty {
        empty
      }
    }
    .navigationTitle("Recurring")
    .navigationBarTitleDisplayMode(.inline)
    .refreshPulse(defaults)
  }

  private var empty: some View {
    ContentUnavailableView {
      Label(
        "Nothing repeats yet",
        systemImage: "repeat"
      )
    } description: {
      Text("""
        A bill, subscription or pay shows \
        here once the same amount has come \
        three times, a steady time apart.
        """)
    }
  }

  private func upcoming(
    _ dues: [Recurring.Due]
  ) -> some View {
    Section {
      ForEach(dues) { due in
        RecurringRow(due.item) {
          Text(due.date, format: Self.day)
            .testID("date")
          if due.isLate {
            Text("Not here yet")
              .foregroundStyle(.orange)
          }
        }
        .boxed("upcoming")
      }
    } header: {
      Text("Next 30 days")
    } footer: {
      Text("""
        Estimates from what came before. \
        Your bank hasn't confirmed them.
        """)
    }
  }

  private func active(
    _ items: [Recurring.Item]
  ) -> some View {
    Section {
      ForEach(items) { item in
        let last = item.last
          .formatted(Self.day)
        let next = item.next
          .formatted(Self.day)
        RecurringRow(item) {
          Text(item.cadence.title)
          Text("Last \(last), next \(next)")
        }
        .boxed("active")
      }
    } header: {
      Text("Repeating")
    } footer: {
      Text("""
        The same name and amount at least \
        three times. A bill whose amount \
        changes isn't found.
        """)
    }
  }

  private func stopped(
    _ items: [Recurring.Item]
  ) -> some View {
    Section {
      ForEach(items) { item in
        let last = item.last
          .formatted(Self.dated)
        RecurringRow(item) {
          Text("Last \(last)")
        }
        .boxed("stopped")
      }
    } header: {
      Text("May have stopped")
    } footer: {
      Text("""
        No newer one is saved here. It \
        may have ended, its name or amount \
        may have changed, or it hasn't \
        reached this iPhone yet.
        """)
    }
  }
}
