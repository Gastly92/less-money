import SwiftUI

/// A main screen's title in the bar at the
/// top, over a line that says a refresh is
/// under way or how fresh the screen is
/// (`BankStatus.line`). In the bar, whose
/// height is fixed, so the list never
/// moves.
private struct StatusTitle: View {
  @Environment(\.now)
  private var now
  /// How the last refresh went.
  @AppStorage private var result: String
  @AppStorage private var unasked: Bool
  @AppStorage private var syncedAt: Double
  /// Where a refresh stands.
  @AppStorage private var phase: String
  private let title: LocalizedStringKey

  init(
    _ title: LocalizedStringKey,
    _ defaults: UserDefaults
  ) {
    self.title = title
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: defaults
    )
    _unasked = AppStorage(
      wrappedValue: false,
      SyncResult.unaskedKey,
      store: defaults
    )
    _syncedAt = AppStorage(
      wrappedValue: 0,
      SyncResult.timeKey,
      store: defaults
    )
    _phase = AppStorage(
      wrappedValue: "",
      AskPhase.key,
      store: defaults
    )
  }

  var body: some View {
    let status = BankStatus(
      banks: [],
      accounts: [],
      result: result,
      syncedAt: syncedAt,
      unasked: unasked,
      phase: phase
    )
    VStack(spacing: 0) {
      Text(title)
        .font(.headline)
        .accessibilityAddTraits(.isHeader)
      if let line = status.line(now: now) {
        Text(line.text)
          .font(.caption)
          .monospacedDigit()
          .foregroundStyle(
            line.isProblem
              ? Color.orange : .secondary
          )
          .minimumScaleFactor(0.7)
          .testID("refreshStatus")
      }
    }
    .lineLimit(1)
    // The bar doesn't grow with the text.
    .dynamicTypeSize(
      ...DynamicTypeSize.xLarge
    )
  }
}

extension View {
  /// Titles a main screen, with where the
  /// refresh `defaults` tell of stands.
  func statusTitle(
    _ title: LocalizedStringKey,
    _ defaults: UserDefaults
  ) -> some View {
    navigationTitle(title)
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .principal) {
          StatusTitle(title, defaults)
        }
      }
  }
}
