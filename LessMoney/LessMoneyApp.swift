import SwiftUI
import UIKit

@main
struct LessMoneyApp: App {
  private let launch: AppLaunch

  init() {
    let info = ProcessInfo.processInfo
    launch = AppLaunch(
      arguments: info.arguments
    )
    // The widget's refresh button runs
    // here, in the app.
    RefreshIntent.action =
      launch.widgetRefresh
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
  }

  @ViewBuilder
  private var content: some View {
    switch launch.store {
    case .success(let container):
      ScreenHost(
        screen: launch.screen,
        defaults: launch.defaults,
        writer: launch.writer,
        refresher: launch.refresher
      )
      .background {
        FeedSync(
          writer: launch.writer,
          defaults: launch.defaults
        )
        BankSync(refresher: launch.refresher)
      }
      .modelContainer(container)
    case .failure(let error):
      StoreErrorView(
        details: error.localizedDescription
      )
    }
  }
}
