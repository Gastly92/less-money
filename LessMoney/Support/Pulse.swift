import Foundation

/// How the light that runs around each box
/// while a refresh is under way moves and
/// fits (`Pulses`).
enum Pulse {
  /// Seconds for one time around.
  static let period: TimeInterval = 2.4

  /// How far around it is at `date`, from
  /// 0 to 1; for none (a still picture), a
  /// fixed place.
  static func turn(
    at date: Date?
  ) -> Double {
    guard let date else {
      return 0.9
    }
    let time = date
      .timeIntervalSinceReferenceDate
    return time.truncatingRemainder(
      dividingBy: period
    ) / period
  }

  /// How round iOS `major` draws a list's
  /// boxes, which it doesn't say.
  static func radius(
    onOS major: Int
  ) -> Double {
    major >= 26 ? 26 : 10
  }
}
