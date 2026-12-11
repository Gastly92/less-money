import Foundation
import SwiftData

/// What the app does at launch: read the
/// launch arguments, open the data store,
/// and set UI tests up. Kept out of the
/// `App` so it can be unit tested.
@MainActor
struct AppLaunch {
  let isUITesting: Bool
  /// The screen to start on: the overview,
  /// or in UI tests the one given with
  /// `-showScreen <id>`.
  let screen: ScreenID
  /// The opened store, or the error that
  /// stopped it from opening.
  let store:
    Result<ModelContainer, any Error>

  /// Opens the store, in memory or on disk.
  typealias Opener = (_ inMemory: Bool)
    throws -> ModelContainer

  init(
    arguments args: [String],
    open: Opener = AppStore.open(inMemory:)
  ) {
    let testing = args.contains("-uiTesting")
    isUITesting = testing
    let id = args
      .drop { $0 != "-showScreen" }
      .dropFirst()
      .first
    let shown = testing
      ? id.flatMap(ScreenID.init(rawValue:))
      : nil
    screen = shown ?? .overview
    if shown == .storeError {
      // The store-error screen opens through
      // the real failure path (a full disk).
      store = .failure(
        CocoaError(.fileWriteOutOfSpace)
      )
    } else {
      store = Result { try open(testing) }
    }
    guard testing else {
      return
    }
    let flag = "-seedData"
    let seed = args.contains(flag)
      || screen.isSeeded
    guard seed,
      case .success(let container) = store
    else { return }
    SeedData.insert(
      into: container.mainContext,
      gaps: screen.hasGaps
    )
  }
}
