import SwiftUI

/// How a row places a name and an amount:
/// side by side, or stacked at
/// accessibility text sizes, where side by
/// side squeezes names into broken words.
enum RowLayout {
  /// Whether to stack them at `size`.
  static func stacks(
    _ size: DynamicTypeSize
  ) -> Bool {
    size.isAccessibilitySize
  }

  /// The layout for `size`.
  static func of(
    _ size: DynamicTypeSize
  ) -> AnyLayout {
    if stacks(size) {
      return AnyLayout(
        VStackLayout(alignment: .leading)
      )
    }
    return AnyLayout(
      HStackLayout(
        alignment: .firstTextBaseline
      )
    )
  }
}
