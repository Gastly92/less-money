import SwiftUI

/// Where a list's boxes (the rounded
/// groups of rows) are on screen, as its
/// rows report while a refresh runs, for
/// the pulse around each (`Pulses`): a
/// list says nothing about them itself.
@MainActor
@Observable
final class Boxes {
  /// One box, by the name its rows give.
  struct Outline: Identifiable {
    let id: String
    let frame: CGRect
  }

  private struct Row {
    let box: String
    let frame: CGRect
  }

  private var rows: [UUID: Row] = [:]

  /// Each box around the rows it has now.
  var outlines: [Outline] {
    Dictionary(
      grouping: rows.values, by: \.box
    )
    .map { box, rows in
      Outline(
        id: box,
        frame: rows.map(\.frame)
          .reduce(.null) { $0.union($1) }
      )
    }
    .sorted { $0.id < $1.id }
  }

  func place(
    _ row: UUID,
    in box: String,
    at frame: CGRect
  ) {
    rows[row] = Row(box: box, frame: frame)
  }

  func remove(_ row: UUID) {
    rows[row] = nil
  }
}

private struct BoxesKey: EnvironmentKey {
  static var defaultValue: Boxes? { nil }
}

private struct StillKey: EnvironmentKey {
  static var defaultValue: Bool { false }
}

extension EnvironmentValues {
  /// Where rows report their places; nil
  /// while no refresh runs.
  var boxes: Boxes? {
    get { self[BoxesKey.self] }
    set { self[BoxesKey.self] = newValue }
  }

  /// Whether to hold the pulse at one
  /// place, for pictures and UI tests.
  var isStill: Bool {
    get { self[StillKey.self] }
    set { self[StillKey.self] = newValue }
  }
}
