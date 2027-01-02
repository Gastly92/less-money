import UIKit

/// The spinner iOS draws above a list
/// pulled down to refresh.
@MainActor
enum PullSpinner {
  /// Draws it clear everywhere: as the list
  /// sprang back it crossed the first row,
  /// and the line under the title already
  /// says a refresh runs. SwiftUI has no
  /// setting for it.
  static func hide() {
    UIRefreshControl.appearance()
      .tintColor = .clear
  }
}
