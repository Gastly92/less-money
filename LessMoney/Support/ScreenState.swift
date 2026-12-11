/// What each screen state needs before it's
/// shown, for UI and snapshot tests.
extension ScreenID {
  /// Screens shown with the sample accounts
  /// (`SeedData`); the rest show an empty
  /// app.
  var isSeeded: Bool {
    switch self {
    case .overview, .overviewGaps:
      true
    default:
      false
    }
  }

  /// Whether the sample adds accounts that
  /// are out of date, in another currency,
  /// or without a balance.
  var hasGaps: Bool {
    self == .overviewGaps
  }
}
