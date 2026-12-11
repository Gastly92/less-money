import SwiftUI

/// Shows one screen (`ScreenID`): where the
/// app starts, and each screen state UI and
/// snapshot tests open directly.
struct ScreenHost: View {
  /// What the store-error screen shows in
  /// snapshots (UI tests open it through
  /// the real failure, in `AppLaunch`).
  private static let error =
    CocoaError(.fileWriteOutOfSpace)
      .localizedDescription

  let screen: ScreenID

  /// Where settings are kept.
  let defaults: UserDefaults

  init(
    screen: ScreenID,
    defaults: UserDefaults
  ) {
    self.screen = screen
    self.defaults = defaults
  }

  var body: some View {
    switch screen {
    case .overview, .overviewEmpty,
      .overviewGaps, .overviewActivity:
      NavigationStack {
        OverviewView(defaults: defaults)
      }
    case .widget, .widgetOn,
      .widgetHidden, .widgetEmpty:
      NavigationStack {
        WidgetSettingsView(
          defaults: defaults
        )
      }
    case .storeError:
      StoreErrorView(details: Self.error)
    }
  }
}
