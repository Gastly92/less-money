import UserNotifications

/// The parts of the notification center
/// the app uses, so tests can fake them.
protocol Alerts {
  func removePendingNotificationRequests(
    withIdentifiers: [String]
  )
  func removeDeliveredNotifications(
    withIdentifiers: [String]
  )
}

extension UNUserNotificationCenter: Alerts {}

/// The template sample's daily reminder,
/// which TestFlight 0.0.1 could schedule.
/// It repeats until removed, and later
/// builds have no switch to turn it off.
enum LegacyReminder {
  /// The ID 0.0.1 scheduled it under.
  static let id = "daily"

  /// Removes it, scheduled or shown, and
  /// nothing else. Needs no permission.
  static func clear(
    from alerts: any Alerts
  ) {
    alerts.removePendingNotificationRequests(
      withIdentifiers: [id]
    )
    alerts.removeDeliveredNotifications(
      withIdentifiers: [id]
    )
  }
}
