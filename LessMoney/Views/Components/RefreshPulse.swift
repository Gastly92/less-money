import SwiftUI

/// Shows a refresh is under way: a long
/// pulse of light runs around one of the
/// list's boxes, drawn over it so nothing
/// moves.
private struct RefreshPulse: ViewModifier {
  /// Where a refresh stands.
  @AppStorage private var phase: String
  @Environment(\.accessibilityReduceMotion)
  private var reducesMotion
  @Environment(\.isStill)
  private var isStill
  private let box: Int

  init(_ defaults: UserDefaults, box: Int) {
    self.box = box
    _phase = AppStorage(
      wrappedValue: "",
      AskPhase.key,
      store: defaults
    )
  }

  func body(content: Content) -> some View {
    content.overlay(alignment: .top) {
      if AskPhase.isRefreshing(phase) {
        ZStack(alignment: .top) {
          Ring(
            box: box,
            moves: !isStill
              && !reducesMotion
          )
          .allowsHitTesting(false)
          .accessibilityHidden(true)
          // For VoiceOver, and small, to
          // cover no row.
          Color.clear
            .frame(width: 1, height: 1)
            .accessibilityElement()
            .accessibilityLabel(
              Text("Refreshing…")
            )
        }
      }
    }
  }
}

/// `BoxRing` in SwiftUI.
private struct Ring: UIViewRepresentable {
  let box: Int
  let moves: Bool

  func makeUIView(
    context _: Context
  ) -> BoxRing {
    BoxRing()
  }

  func updateUIView(
    _ ring: BoxRing,
    context _: Context
  ) {
    ring.show(around: box, moves: moves)
  }
}

extension View {
  /// Runs a pulse of light around the
  /// list's box number `box` (0 is the top
  /// one) while a refresh is under way, as
  /// `defaults` say.
  func refreshPulse(
    _ defaults: UserDefaults,
    box: Int = 0
  ) -> some View {
    modifier(
      RefreshPulse(defaults, box: box)
    )
  }
}
