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
    case .overviewActivity:
      .card
    case .overviewEmpty, .storeError:
      nil
    }
  }
}
