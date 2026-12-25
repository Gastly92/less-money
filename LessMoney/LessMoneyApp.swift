import SwiftUI
import UIKit

@main
struct LessMoneyApp: App {
  private let launch: AppLaunch
  /// What iOS runs when it wakes the app
  /// in the background to refresh.
  private let wake: Wake?

  init() {
    let info = ProcessInfo.processInfo
    launch = AppLaunch(
      arguments: info.arguments
    )
    // The widget's refresh button runs
    // here, in the app.
    RefreshIntent.action =
      launch.widgetRefresh
    wake = launch.wake
    if launch.isUITesting {
      // No UIKit animations (screen pushes,
      // sheets, menus): a long-press that
      // lands while a screen is still
      // sliding in turns into a tap.
      UIView.setAnimationsEnabled(false)
    }
  }

  var body: some Scene {
    WindowGroup {
      content
    }
    // Only iOS runs this, so it holds
    // nothing but the call.
    .backgroundTask(
      .appRefresh(Wake.id)
    ) { [wake] in await wake?.run() }
  }

  @ViewBuilder
  private var content: some View {
    switch launch.store {
    case .success(let container):
      ScreenHost(
        screen: launch.screen,
        defaults: launch.defaults,
        writer: launch.writer,
        refresher: launch.refresher,
        syncs: true,
        jumpable: launch.jumpable
      )
      .modelContainer(container)
    case .failure(let error):
      StoreErrorView(
        details: error.localizedDescription
      )
    }
  }
}
