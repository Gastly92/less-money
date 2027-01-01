@testable import LessMoney
import SwiftUI
import XCTest

/// The light around a list's top box while
/// a refresh runs.
@MainActor
final class BoxRingTests: XCTestCase {
  /// Two boxes, of three rows and two,
  /// more with `adds`.
  private struct Page: View {
    let defaults: UserDefaults
    let adds: Bool

    var body: some View {
      List {
        Section {
          ForEach(
            0..<(adds ? 5 : 3), id: \.self
          ) {
            Text(verbatim: "A\($0)")
          }
        }
        Section {
          ForEach(0..<40, id: \.self) {
            Text(verbatim: "B\($0)")
          }
        }
      }
      .refreshPulse(defaults)
    }
  }

  private let defaults = UserDefaults(
    suiteName: "ring.\(UUID())"
  ) ?? .standard
  private let window = UIWindow(
    frame: CGRect(
      x: 0, y: 0, width: 390, height: 844
    )
  )

  private func show(
    adds: Bool
  ) -> UIHostingController<Page> {
    let host = UIHostingController(
      rootView: Page(
        defaults: defaults, adds: adds
      )
    )
    window.rootViewController = host
    window.isHidden = false
    window.layoutIfNeeded()
    return host
  }

  private func set(_ phase: AskPhase?) {
    defaults.set(
      phase?.rawValue, forKey: AskPhase.key
    )
  }

  private func list(
    in view: UIView
  ) -> UICollectionView? {
    view as? UICollectionView
      ?? view.subviews.lazy
      .compactMap { self.list(in: $0) }
      .first
  }

  private var light: CALayer? {
    list(in: window)?.layer.sublayers?
      .first { $0.name == BoxRing.name }
  }

  /// Around the `count` rows the top box
  /// has on screen.
  private func fits(_ count: Int) -> Bool {
    guard let list = list(in: window),
      let light
    else { return false }
    let rows = (0..<count).compactMap {
      list.cellForItem(
        at: IndexPath(item: $0, section: 0)
      )?
      .frame
    }
    let box = rows.reduce(CGRect.null) {
      $0.union($1)
    }
    let around = light.frame.insetBy(
      dx: BoxRing.margin,
      dy: BoxRing.margin
    )
    return rows.count == count
      && abs(box.minY - around.minY) < 1
      && abs(box.maxY - around.maxY) < 1
      && abs(box.width - around.width) < 1
  }

  /// Until `done`, for up to ten seconds:
  /// SwiftUI draws in its own time.
  private func wait(
    _ done: () -> Bool
  ) async throws {
    for _ in 0..<100 where !done() {
      try await Task.sleep(
        for: .milliseconds(100)
      )
      window.layoutIfNeeded()
    }
    XCTAssertTrue(done())
  }

  /// A refresh that starts with the list
  /// on screen lights the whole top box,
  /// not only a row of it, and only that
  /// one; it scrolls with the rows, grows
  /// with the box, and goes when the
  /// refresh ends.
  func testStartsOnAShownList()
    async throws {
    let host = show(adds: false)
    try await wait {
      self.list(in: self.window)?
        .visibleCells.isEmpty == false
    }
    XCTAssertNil(light)
    set(.refreshing)
    try await wait { self.fits(3) }
    let shown = list(in: window)
    let lights = shown?.layer.sublayers?
      .filter { $0.name == BoxRing.name }
    XCTAssertEqual(lights?.count, 1)
    let sweep = light?.sublayers?.first
    XCTAssertEqual(
      sweep?.animationKeys(), ["turn"]
    )
    // In the content, so scrolling moves
    // it with no work.
    let place = light?.frame
    shown?.contentOffset.y += 30
    window.layoutIfNeeded()
    XCTAssertEqual(light?.frame, place)
    shown?.contentOffset.y -= 30
    host.rootView = Page(
      defaults: defaults, adds: true
    )
    try await wait { self.fits(5) }
    set(nil)
    try await wait { self.light == nil }
  }

  /// No list, or no such box: no light.
  func testNothingToLight() {
    let ring = BoxRing()
    ring.show(around: 0, moves: false)
    window.isHidden = false
    window.addSubview(ring)
    window.layoutIfNeeded()
    XCTAssertNil(light)
    let empty = UICollectionView(
      frame: window.bounds,
      collectionViewLayout:
        UICollectionViewFlowLayout()
    )
    window.addSubview(empty)
    ring.setNeedsLayout()
    window.layoutIfNeeded()
    XCTAssertEqual(light?.isHidden, true)
  }

  func testRadius() {
    let round = [18, 26].map(
      Pulse.radius(onOS:)
    )
    XCTAssertEqual(round, [10, 26])
  }

  /// Unless told, the pulse moves.
  func testMovesByDefault() {
    let values = EnvironmentValues()
    XCTAssertFalse(values.isStill)
  }
}
