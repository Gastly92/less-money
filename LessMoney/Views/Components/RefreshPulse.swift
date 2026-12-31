import SwiftUI

/// Shows a refresh is under way: a long
/// pulse of light runs around each of the
/// list's boxes (`boxed`), drawn over them
/// so nothing moves.
private struct RefreshPulse: ViewModifier {
  /// Where a refresh stands.
  @AppStorage private var phase: String
  @State private var boxes: Boxes

  init(_ defaults: UserDefaults) {
    _phase = AppStorage(
      wrappedValue: "",
      AskPhase.key,
      store: defaults
    )
    _boxes = State(initialValue: Boxes())
  }

  func body(content: Content) -> some View {
    let isOn = AskPhase.isRefreshing(phase)
    content
      .environment(
        \.boxes, isOn ? boxes : nil
      )
      .overlay {
        if isOn {
          Pulses(boxes: boxes)
        }
      }
      .overlay(alignment: .top) {
        if isOn {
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

/// The light around each box. With Reduce
/// Motion on, the whole edge is lit and
/// nothing moves.
private struct Pulses: View {
  private static let radius = Pulse.radius(
    onOS: ProcessInfo.processInfo
      .operatingSystemVersion.majorVersion
  )

  @Environment(\.accessibilityReduceMotion)
  private var reducesMotion
  @Environment(\.isStill)
  private var isStill
  private let boxes: Boxes

  init(boxes: Boxes) {
    self.boxes = boxes
  }

  var body: some View {
    let stops = isStill || reducesMotion
    GeometryReader { space in
      let origin = space.frame(in: .global)
        .origin
      TimelineView(
        .animation(paused: stops)
      ) { time in
        let turn = Pulse.turn(
          at: isStill ? nil : time.date
        )
        ZStack(alignment: .topLeading) {
          ForEach(boxes.outlines) { box in
            ring(turn)
              .frame(
                width: box.frame.width,
                height: box.frame.height
              )
              .offset(
                x: box.frame.minX - origin.x,
                y: box.frame.minY - origin.y
              )
          }
        }
      }
    }
    .allowsHitTesting(false)
    .accessibilityHidden(true)
  }

  /// A crisp line over its own glow.
  private func ring(
    _ turn: Double
  ) -> some View {
    let shape = RoundedRectangle(
      cornerRadius: Self.radius,
      style: .continuous
    )
    let light = light(turn)
    return ZStack {
      shape.stroke(light, lineWidth: 6)
        .blur(radius: 6)
      shape.strokeBorder(
        light, lineWidth: 2.5
      )
    }
  }

  /// Brightest at its head, `turn` of the
  /// way around, and fading behind it.
  private func light(
    _ turn: Double
  ) -> AngularGradient {
    let faint = Color.accentColor
      .opacity(0.15)
    let colors: [Color] = reducesMotion
      ? [.accentColor, .accentColor]
      : [
        faint, faint, .indigo,
        .accentColor, .cyan, faint,
      ]
    return AngularGradient(
      colors: colors,
      center: .center,
      angle: .degrees(turn * 360)
    )
  }
}

/// A row's background while a refresh
/// runs: as the list draws it, reporting
/// where it is.
private struct BoxRow: View {
  @State private var id: UUID
  private let box: String
  private let boxes: Boxes

  init(_ box: String, in boxes: Boxes) {
    self.box = box
    self.boxes = boxes
    _id = State(initialValue: UUID())
  }

  var body: some View {
    Color(.secondarySystemGroupedBackground)
      .onGeometryChange(for: CGRect.self) {
        $0.frame(in: .global)
      } action: {
        boxes.place(id, in: box, at: $0)
      }
      .onDisappear {
        boxes.remove(id)
      }
  }
}

/// A row of the box named `box`. The list
/// draws its background itself, tap
/// highlight included, but while a
/// refresh runs.
private struct Boxed: ViewModifier {
  @Environment(\.boxes)
  private var boxes
  private let box: String

  init(_ box: String) {
    self.box = box
  }

  func body(content: Content) -> some View {
    content.listRowBackground(
      boxes.map { BoxRow(box, in: $0) }
    )
  }
}

/// `Boxed` for a row that always has a
/// background of its own, over the list's.
private struct BoxedOver<Fill: View>:
  ViewModifier {
  @Environment(\.boxes)
  private var boxes
  private let box: String
  private let fill: Fill

  init(_ box: String, fill: Fill) {
    self.box = box
    self.fill = fill
  }

  func body(content: Content) -> some View {
    content.listRowBackground(
      ZStack {
        if let boxes {
          BoxRow(box, in: boxes)
        } else {
          Color(
            .secondarySystemGroupedBackground
          )
        }
        fill
      }
    )
  }
}

extension View {
  /// Runs a pulse of light around the
  /// list's boxes while a refresh is under
  /// way, as `defaults` say.
  func refreshPulse(
    _ defaults: UserDefaults
  ) -> some View {
    modifier(RefreshPulse(defaults))
  }

  /// This row is in the box named `box`:
  /// one name for each section. On each
  /// row, as on several at once (a
  /// `ForEach`) only one is reported.
  func boxed(_ box: String) -> some View {
    modifier(Boxed(box))
  }

  /// The same, with `fill` over the row's
  /// background.
  func boxed(
    _ box: String,
    fill: some View
  ) -> some View {
    modifier(BoxedOver(box, fill: fill))
  }
}
