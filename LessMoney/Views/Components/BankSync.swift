import SwiftData
import SwiftUI

/// Refreshes linked banks when the app
/// opens and each time it comes back
/// (`Refresher`), first deleting sample
/// accounts 0.5.0 could save
/// (`LegacySamples`). Draws nothing.
struct BankSync: View {
  @Environment(\.modelContext)
  private var context
  @Environment(\.scenePhase)
  private var phase
  @Environment(\.now)
  private var now
  private let refresher: Refresher

  init(refresher: Refresher) {
    self.refresher = refresher
  }

  var body: some View {
    Color.clear.task(id: phase) {
      await refresh()
    }
  }

  private func refresh() async {
    if phase == .active {
      LegacySamples.clear(from: context)
      await refresher.run(
        in: context, now: now
      )
    }
  }
}
