import Foundation
import SwiftData
import UserNotifications

/// What the app does at launch: read the
/// launch arguments, open the data store,
/// clear 0.0.1's reminder (`LegacyReminder`)
/// and 0.5.0's sample accounts
/// (`LegacySamples`), and set UI tests up.
/// Kept out of the `App` so it can be unit
/// tested.
@MainActor
struct AppLaunch {
  /// The UserDefaults suite UI tests use, so
  /// every run starts clean.
  static let testSuite = "uiTesting"

  let isUITesting: Bool
  /// The screen to start on: the overview,
  /// or in UI tests the one given with
  /// `-showScreen <id>`.
  let screen: ScreenID
  /// The opened store, or the error that
  /// stopped it from opening.
  let store:
    Result<ModelContainer, any Error>
  /// Where settings are kept.
  let defaults: UserDefaults
  /// Where the widget's feed goes: in UI
  /// tests, a file of their own.
  let writer: FeedWriter
  /// Refreshes linked banks: in UI tests,
  /// with no network and the token in
  /// memory (set for linked screens).
  let refresher: Refresher

  /// Opens the store, in memory or on disk.
  typealias Opener = (_ inMemory: Bool)
    throws -> ModelContainer

  init(
    arguments args: [String],
    open: Opener = AppStore.open(inMemory:),
    alerts: () -> any Alerts = {
      UNUserNotificationCenter.current()
    }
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
    defaults = testing
      ? Self.cleanDefaults() : .standard
    writer = FeedWriter(
      store: testing
        ? shown?.feedFile ?? Self.scratch
        : FeedFile.shared
    )
    refresher = testing
      ? Self.offline(screen, defaults)
      : Refresher(
        tokens: Keychain(),
        defaults: .standard,
        transport: URLSession.shared
      )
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
      Self.clearOld(store, alerts())
      return
    }
    screen.prepare(defaults, now: .now)
    let asked = args.contains("-seedData")
      ? SeedData.Sample.everyKind : nil
    let sample = screen.sample ?? asked
    guard let sample,
      case .success(let container) = store
    else { return }
    SeedData.insert(
      into: container.mainContext,
      sample
    )
  }

  /// Deletes what older versions left:
  /// 0.0.1's reminder and 0.5.0's sample
  /// accounts.
  private static func clearOld(
    _ store:
      Result<ModelContainer, any Error>,
    _ alerts: any Alerts
  ) {
    LegacyReminder.clear(from: alerts)
    if case .success(let opened) = store {
      LegacySamples.clear(
        from: opened.mainContext
      )
    }
  }

  /// UI tests' refresher: no network, and
  /// a token in memory for linked screens.
  private static func offline(
    _ screen: ScreenID,
    _ defaults: UserDefaults
  ) -> Refresher {
    Refresher(
      tokens: MemoryTokens(
        screen.savedToken
      ),
      defaults: defaults,
      transport: NoNetwork()
    )
  }

  /// UI tests' widget feed, apart from the
  /// phone's.
  private static let scratch = FeedFile(
    url: .temporaryDirectory
      .appending(path: "feed.json")
  )

  /// UI tests' settings, emptied.
  private static func cleanDefaults()
    -> UserDefaults {
    let suite = testSuite
    let clean = UserDefaults(
      suiteName: suite
    ) ?? .standard
    clean.removePersistentDomain(
      forName: suite
    )
    return clean
  }
}
