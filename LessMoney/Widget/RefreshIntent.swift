import AppIntents
import Foundation

/// The widget's refresh button: fetches
/// the linked banks' changes and redraws
/// the widget, without opening the app.
/// As a `LiveActivityIntent`, iOS runs it
/// in the app's process, started in the
/// background if need be, where the token
/// and the store are; the widget's own
/// process never runs it. Compiled into
/// both, since the widget's button names
/// it.
struct RefreshIntent: LiveActivityIntent {
  /// What a refresh does, given the time.
  typealias Action =
    @MainActor (Date) async -> Void

  static let title:
    LocalizedStringResource =
      "Refresh Less Money"

  /// Set by the app when it starts
  /// (`AppLaunch.widgetRefresh`).
  @MainActor
  static var action: Action?

  @MainActor
  func perform() async
    -> some IntentResult {
    await Self.action?(.now)
    return .result()
  }
}
