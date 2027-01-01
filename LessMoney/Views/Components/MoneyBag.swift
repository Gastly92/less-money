import SwiftUI

/// Net cash's mood beside its name: a gold
/// money bag, or a gray one that sheds a
/// tear. Decoration, as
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
        .overlay(alignment: .topTrailing) {
          Text(verbatim: "💧")
            .font(.caption2)
            .offset(x: 6)
        }
    }
  }
}

extension Overview.Mood {
  /// The light behind the row: gold, or a
  /// gloomy gray, gone before it reaches
  /// the row's edges.
  var glow: EllipticalGradient {
    let color: Color = self == .rich
      ? .yellow : .gray
    return EllipticalGradient(
      colors: [
        color.opacity(0.4),
        color.opacity(0),
      ]
    )
  }
}

extension View {
  /// Lights this row of a list for `mood`,
  /// with no lines around it.
  func mood(
    _ mood: Overview.Mood?
  ) -> some View {
    listRowSeparator(
      mood == nil ? .automatic : .hidden
    )
    .listRowBackground(
      ZStack {
        Color(
          .secondarySystemGroupedBackground
        )
        mood?.glow
      }
    )
  }
}
