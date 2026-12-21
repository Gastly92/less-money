import SwiftData
import SwiftUI

/// Refreshes linked banks when the app
/// opens and each time it comes back,
/// asking the banks for their newest
/// transactions too (`Refresher`'s
/// `refreshNow`). Leaving the app stops
/// the refreshes that follow. Draws
/// nothing.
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
      await refresher.refreshNow(
        in: context, now: now
      )
    }
  }
}
