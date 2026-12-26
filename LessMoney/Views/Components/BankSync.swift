import SwiftData
import SwiftUI

/// Refreshes linked banks when the app
/// opens and each time it comes back:
/// what Plaid already has, without
/// asking the banks for their newest
/// transactions (that's a pull down on
/// the overview, Refresh now or the
/// widget's button). Each time
/// the app opens, comes back or leaves,
/// it also asks iOS for a background
/// wake later (`Wake`). Draws nothing.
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
    Wake.plan(for: refresher, from: now)
    if phase == .active {
      await refresher.run(
        in: context, now: now
      )
    }
  }
}
