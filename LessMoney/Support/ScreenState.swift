import Foundation

/// What each screen state needs before it's
/// shown, for UI and snapshot tests.
extension ScreenID {
  /// The sample accounts the screen shows
  /// (`SeedData`), or nil for an empty app.
  /// Each state fits on one phone screen:
  /// a list draws only the rows in view.
  var sample: SeedData.Sample? {
    switch self {
    case .overview:
      .everyKind
    case .overviewGaps:
      .gaps
    case .overviewActivity, .widget,
      .widgetOn, .widgetHidden:
      .card
    case .overviewEmpty, .widgetEmpty,
      .storeError:
      nil
    }
  }

  /// Sets `defaults` up for this screen:
  /// the widget on for `widgetOn`,
  /// `widgetHidden` and `widgetEmpty`, and
  /// hiding details for `widgetHidden`.
  func prepare(_ defaults: UserDefaults) {
    let shown: [Self] = [
      .widgetOn, .widgetHidden, .widgetEmpty,
    ]
    defaults.set(
      shown.contains(self),
      forKey: WidgetFeed.onKey
    )
    defaults.set(
      self == .widgetHidden,
      forKey: WidgetFeed.hidesKey
    )
  }
}
