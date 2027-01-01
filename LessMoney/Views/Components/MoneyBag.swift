import SwiftUI

/// Net cash's mood beside its name: a gold
/// money bag, or a gray one that's gone
/// flat and sheds a tear. Decoration, as
/// the amount says the same.
struct MoneyBag: View {
  private let mood: Overview.Mood

  init(_ mood: Overview.Mood) {
    self.mood = mood
  }

  var body: some View {
    picture
      .accessibilityHidden(true)
  }

  @ViewBuilder
  private var picture: some View {
    switch mood {
    case .rich:
      Text(verbatim: "💰")
        .shadow(color: .yellow, radius: 5)
    case .broke:
      Text(verbatim: "💰")
        .grayscale(1)
        .scaleEffect(
          x: 1.1, y: 0.7, anchor: .bottom
        )
        .overlay(alignment: .topTrailing) {
          Text(verbatim: "💧")
            .font(.caption2)
            .offset(x: 6)
        }
    }
  }
}

extension Overview.Mood {
  /// What's behind the row: gold, or a
  /// gloomy gray.
  var glow: LinearGradient {
    let colors: [Color] = switch self {
    case .rich:
      [
        .yellow.opacity(0.5),
        .orange.opacity(0.15),
      ]
    case .broke:
      [
        .gray.opacity(0.35),
        .indigo.opacity(0.12),
      ]
    }
    return LinearGradient(
      colors: colors,
      startPoint: .leading,
      endPoint: .trailing
    )
  }
}
