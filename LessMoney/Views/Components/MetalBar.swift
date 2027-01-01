import SwiftUI

/// The bar of metal Net cash is on: gold
/// when more is held than owed, cold steel
/// when less. Once `isSwept`, a glint has
/// run across it. The same in dark mode.
private struct MetalBar: View {
  let mood: Overview.Mood
  let isSwept: Bool

  var body: some View {
    LinearGradient(
      stops: mood.metal,
      startPoint: .top,
      endPoint: .bottom
    )
    .overlay {
      GeometryReader { bar in
        let width = bar.size.width
        LinearGradient(
          colors: [
            .white.opacity(0),
            .white.opacity(0.7),
            .white.opacity(0),
          ],
          startPoint: .leading,
          endPoint: .trailing
        )
        .frame(width: width / 3)
        .offset(
          x: isSwept ? width : -width / 3
        )
      }
    }
    .clipped()
  }
}

extension Overview.Mood {
  /// What's written on the metal: dark, as
  /// the metal is light in dark mode too.
  var ink: Color { .black.opacity(0.85) }

  /// Light from above, with the sharp
  /// change halfway that polish has.
  var metal: [Gradient.Stop] {
    let isGold = self == .rich
    let hue = isGold ? 0.12 : 0.58
    let depth = isGold ? 0.8 : 0.19
    let dim = isGold ? 0 : 0.13
    func stop(
      _ place: Double,
      _ tint: Double,
      _ light: Double
    ) -> Gradient.Stop {
      Gradient.Stop(
        color: Color(
          hue: hue,
          saturation: depth * tint,
          brightness: light
        ),
        location: place
      )
    }
    return [
      stop(0, 0.4, 1 - dim / 3),
      stop(0.48, 0.85, 0.95 - dim),
      stop(0.52, 1, 0.88 - dim),
      stop(1, 0.85, 0.94 - dim),
    ]
  }
}

extension View {
  /// Puts this row of a list on metal for
  /// `mood`, with no lines around it; a
  /// plain row without one.
  func metal(
    _ mood: Overview.Mood?,
    isSwept: Bool
  ) -> some View {
    foregroundStyle(mood?.ink ?? .primary)
    .fontWeight(mood == nil ? nil : .bold)
    .listRowSeparator(
      mood == nil ? .automatic : .hidden
    )
    .listRowBackground(
      ZStack {
        Color(
          .secondarySystemGroupedBackground
        )
        if let mood {
          MetalBar(
            mood: mood, isSwept: isSwept
          )
        }
      }
    )
  }
}
