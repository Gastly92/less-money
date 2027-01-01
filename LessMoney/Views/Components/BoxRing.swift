import Combine
import UIKit

/// A light around one box (section) of the
/// list this view is laid over. The light
/// is a layer inside the list's own
/// scrolling content, turned by Core
/// Animation: neither scrolling nor its
/// movement asks the app to draw anything.
/// A SwiftUI `List` is a collection view,
/// which knows where its rows are; if a
/// later iOS makes it something else, no
/// light shows and nothing else changes.
final class BoxRing: UIView {
  /// The light layer's name, for tests.
  static let name = "pulse"
  /// Room around the box for the glow.
  static let margin: CGFloat = 12

  /// The line and the glow around it, each
  /// wider and fainter: no blur, which has
  /// to be worked out again every frame.
  private static let strokes:
    [(width: CGFloat, alpha: CGFloat)] = [
      (20, 0.08), (13, 0.14), (7, 0.3),
      (2.5, 1),
    ]

  private let light = CALayer()
  /// The colors, turning behind the
  /// ring-shaped hole in `light`.
  private let sweep = CAGradientLayer()
  private var box = 0
  private var isPainted = false
  private var moves = false
  private weak var list: UICollectionView?
  private var changes: AnyCancellable?

  /// The collection view nearest to
  /// `view`: in its closest ancestor that
  /// has one.
  private static func list(
    near view: UIView
  ) -> UICollectionView? {
    var parent = view.superview
    while let next = parent {
      if let found = list(in: next) {
        return found
      }
      parent = next.superview
    }
    return nil
  }

  private static func list(
    in view: UIView
  ) -> UICollectionView? {
    view as? UICollectionView
      ?? view.subviews.lazy
      .compactMap { list(in: $0) }
      .first
  }

  /// Where the box is in the list's
  /// content, counting only sections with
  /// rows.
  private static func frame(
    of box: Int,
    in list: UICollectionView
  ) -> CGRect {
    let full = (0..<list.numberOfSections)
      .filter {
        list.numberOfItems(inSection: $0) > 0
      }
      .dropFirst(box)
    guard let section = full.first else {
      return .null
    }
    let rows = list.numberOfItems(
      inSection: section
    )
    return (0..<rows)
      .compactMap {
        list.layoutAttributesForItem(
          at: IndexPath(
            item: $0, section: section
          )
        )?
        .frame
      }
      .reduce(.null) { $0.union($1) }
  }

  /// Lights box number `box`; `moves` runs
  /// the light around it. Told the same
  /// again, as on each change to the list,
  /// it runs on.
  func show(around box: Int, moves: Bool) {
    self.box = box
    setNeedsLayout()
    guard !isPainted || moves != self.moves
    else {
      return
    }
    isPainted = true
    self.moves = moves
    paint()
    sweep.removeAllAnimations()
    if moves {
      let turn = CABasicAnimation(
        keyPath: "transform.rotation.z"
      )
      turn.fromValue = 0
      turn.toValue = 2 * Double.pi
      turn.duration = Pulse.period
      turn.repeatCount = .infinity
      // Goes on when the app comes back.
      turn.isRemovedOnCompletion = false
      sweep.add(turn, forKey: "turn")
    }
  }

  override func didMoveToWindow() {
    super.didMoveToWindow()
    changes = nil
    list = nil
    light.removeFromSuperlayer()
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    attach()
    if let list {
      place(
        around: Self.frame(
          of: box, in: list
        )
      )
    }
  }

  /// Joins the list once it's there, and
  /// follows it as rows come and go.
  private func attach() {
    guard window != nil, list == nil,
      let found = Self.list(near: self)
    else {
      return
    }
    list = found
    found.layer.addSublayer(light)
    changes = found
      .publisher(for: \.contentSize)
      .sink { [weak self] _ in
        self?.setNeedsLayout()
      }
  }

  /// Brightest at its head, and fading
  /// behind it.
  private func paint() {
    let faint = UIColor.systemBlue
      .withAlphaComponent(0.15)
    let colors: [UIColor] = [
      faint, faint, .systemIndigo,
      .systemBlue, .systemCyan, faint,
    ]
    light.name = Self.name
    // Over the rows.
    light.zPosition = 1000
    sweep.type = .conic
    sweep.colors = colors.map(\.cgColor)
    sweep.startPoint = CGPoint(
      x: 0.5, y: 0.5
    )
    sweep.endPoint = CGPoint(x: 1, y: 0.5)
    sweep.transform =
      CATransform3DMakeRotation(
        Pulse.still * 2 * .pi, 0, 0, 1
      )
    light.addSublayer(sweep)
  }

  private func place(
    around frame: CGRect
  ) {
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    light.isHidden = frame.isNull
    if !frame.isNull {
      light.frame = frame.insetBy(
        dx: -Self.margin, dy: -Self.margin
      )
      let size = light.bounds.size
      // As wide as it is when turned.
      let side = hypot(
        size.width, size.height
      )
      sweep.bounds = CGRect(
        x: 0, y: 0, width: side, height: side
      )
      sweep.position = CGPoint(
        x: light.bounds.midX,
        y: light.bounds.midY
      )
      light.mask = ring(in: light.bounds)
    }
    CATransaction.commit()
  }

  /// The ring's shape: what shows of the
  /// colors.
  private func ring(
    in bounds: CGRect
  ) -> CALayer {
    let version = ProcessInfo.processInfo
      .operatingSystemVersion
    let edge = UIBezierPath(
      roundedRect: bounds.insetBy(
        dx: Self.margin, dy: Self.margin
      ),
      cornerRadius: Pulse.radius(
        onOS: version.majorVersion
      )
    )
    let mask = CALayer()
    mask.frame = bounds
    for stroke in Self.strokes {
      let line = CAShapeLayer()
      line.path = edge.cgPath
      line.fillColor = nil
      line.strokeColor = UIColor.black
        .withAlphaComponent(stroke.alpha)
        .cgColor
      line.lineWidth = stroke.width
      mask.addSublayer(line)
    }
    return mask
  }
}
