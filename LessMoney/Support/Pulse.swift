import SwiftUI

/// How the light that runs around a list's
/// top box while a refresh is under way
/// moves and fits (`BoxRing`).
enum Pulse {
  /// Seconds for one time around.
  static let period: TimeInterval = 2.4
  /// How far around it's held, of 1, for
  /// pictures and with Reduce Motion.
  static let still = 0.9

  /// How round iOS `major` draws a list's
  /// boxes, which it doesn't say.
  static func radius(
    onOS major: Int
  ) -> Double {
    major >= 26 ? 26 : 10
  }
}

private struct StillKey: EnvironmentKey {
  static var defaultValue: Bool { false }
}

extension EnvironmentValues {
  /// Whether to hold the pulse at one
  /// place, for pictures and UI tests.
  var isStill: Bool {
    get { self[StillKey.self] }
    set { self[StillKey.self] = newValue }
  }
}
