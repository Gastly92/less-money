import SwiftUI

/// Says a refresh is under way, in the
/// middle of the navigation bar, where it
/// comes and goes without moving the
/// screen. A still image, as snapshots
/// need.
private struct RefreshNote: ViewModifier {
  /// Where a refresh stands.
  @AppStorage private var phase: String

  init(_ defaults: UserDefaults) {
    _phase = AppStorage(
      wrappedValue: "",
      AskPhase.key,
      store: defaults
    )
  }

  func body(content: Content) -> some View {
    content.toolbar {
      if AskPhase.isRefreshing(phase) {
        ToolbarItem(placement: .principal) {
          HStack(spacing: 4) {
            Image(
              systemName: "arrow.clockwise"
            )
            .accessibilityHidden(true)
            Text("Refreshing…")
          }
          .font(.footnote)
          .foregroundStyle(.secondary)
        }
      }
    }
  }
}

extension View {
  /// Shows in the navigation bar when a
  /// refresh is under way, as `defaults`
  /// say.
  func refreshNote(
    _ defaults: UserDefaults
  ) -> some View {
    modifier(RefreshNote(defaults))
  }
}
