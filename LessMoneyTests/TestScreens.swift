@testable import LessMoney
import SwiftData
import SwiftUI
import XCTest

/// Screens for snapshot and App Store tests:
/// each as `ScreenHost` shows it, set up as
/// in UI tests, on a fixed day.
@MainActor
enum TestScreens {
  /// Noon, Jan 15 2026, UTC, so dates on
  /// screen never change.
  static let now = Date(
    timeIntervalSince1970: 1_768_478_400
  )

  /// Every screen's store, kept for the
  /// whole run: SwiftUI keeps a drawn
  /// screen's @Query listening, and one
  /// whose store was freed crashes on the
  /// next save.
  private static var stores: [ModelContainer]
    = []

  /// `screen`, with the Sandbox banks
  /// where it needs them, or with
  /// `sample`'s.
  static func page(
    _ screen: ScreenID,
    sample: SeedData.Sample? = nil
  ) throws -> some View {
    let store = try AppStore.open(
      inMemory: true
    )
    stores.append(store)
    if let banks = sample
      ?? screen.sample {
      SeedData.insert(
        into: store.mainContext,
        now: now,
        banks
      )
    }
    let suite = "snapshot.\(screen.rawValue)"
    let defaults = try XCTUnwrap(
      UserDefaults(suiteName: suite)
    )
    defaults.removePersistentDomain(
      forName: suite
    )
    // Snapshots fetch nothing. As at
    // launch, the refresher comes first:
    // it drops a stale ask phase.
    let refresher = Refresher(
      tokens: MemoryTokens(
        screen.savedToken
      ),
      defaults: defaults,
      transport: NoNetwork()
    )
    screen.prepare(defaults, now: now)
    return ScreenHost(
      screen: screen,
      defaults: defaults,
      // Snapshots save nothing.
      writer: FeedWriter(
        store: FeedFile(url: nil)
      ),
      refresher: refresher,
      syncs: false,
      jumpable: false
    )
    .modelContainer(store)
    .environment(\.now, now)
    .transaction { $0.animation = nil }
  }
}
