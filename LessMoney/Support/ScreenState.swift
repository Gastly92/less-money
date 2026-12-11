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
      .widgetOn, .widgetHidden,
      .widgetUnsaved:
      .card
    case .overviewEmpty, .widgetEmpty,
      .storeError:
      nil
    }
  }

  /// The feed file in UI tests, if not
  /// their own: none for `widgetUnsaved`,
  /// so saving keeps failing there.
  var feedFile: FeedFile? {
    self == .widgetUnsaved
      ? FeedFile(url: nil) : nil
  }

  /// Sets `defaults` up for this screen:
  /// the widget on for every widget screen
  /// but `widget`, hiding details for
  /// `widgetHidden` and `widgetUnsaved`,
  /// and the unapplied change for
  /// `widgetUnsaved`.
  func prepare(_ defaults: UserDefaults) {
    let shown: [Self] = [
      .widgetOn, .widgetHidden, .widgetEmpty,
      .widgetUnsaved,
    ]
    let hidden: [Self] = [
      .widgetHidden, .widgetUnsaved,
    ]
    defaults.set(
      shown.contains(self),
      forKey: WidgetFeed.onKey
    )
    defaults.set(
      hidden.contains(self),
      forKey: WidgetFeed.hidesKey
    )
    defaults.set(
      self == .widgetUnsaved,
      forKey: WidgetFeed.unsavedKey
    )
  }
}
