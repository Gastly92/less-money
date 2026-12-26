import Foundation
import SwiftData
import UserNotifications

/// What the app does at launch: read the
/// launch arguments, open the data store,
/// clear 0.0.1's reminder (`LegacyReminder`)
/// and set UI tests up. Kept out of the
/// `App` so it can be unit tested.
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
  /// In UI tests, with `-screenJumps`:
  /// hidden buttons show any screen
  /// without relaunching (`ScreenHost`).
  let jumpable: Bool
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
    jumpable = testing
      && args.contains("-screenJumps")
    defaults = testing
      ? Self.cleanDefaults() : .standard
    writer = testing
      ? Self.feed(for: screen)
      : FeedWriter(
        store: FeedFile.shared,
        fetches: .shared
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
      LegacyReminder.clear(from: alerts())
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

  /// The refresh the widget's button and
  /// a background wake run, on this
  /// launch's store, token and feed; nil
  /// if the store didn't open.
  private var refresh: WidgetRefresh? {
    guard let opened = try? store.get()
    else { return nil }
    return WidgetRefresh(
      refresher: refresher,
      writer: writer,
      defaults: defaults,
      context: opened.mainContext
    )
  }

  /// What the widget's refresh button
  /// runs; nil if the store didn't open.
  var widgetRefresh: RefreshIntent.Action? {
    guard let refresh else {
      return nil
    }
    return { await refresh.run(now: $0) }
  }

  /// What a background wake runs; nil if
  /// the store didn't open.
  var wake: Wake? {
    refresh.map { Wake(refresh: $0) }
  }

  /// Empties `context` and UI tests'
  /// settings, then sets both up as a
  /// launch on `screen` does, so a jump
  /// (`ScreenHost`) shows the screen as a
  /// fresh launch would. Gives the
  /// screen's refresher, made, as at
  /// launch, before its settings are.
  static func reset(
    _ context: ModelContext,
    defaults: UserDefaults,
    for screen: ScreenID
  ) throws -> Refresher {
    try context.fetch(
      FetchDescriptor<Entry>()
    )
    .forEach(context.delete)
    try context.fetch(
      FetchDescriptor<Account>()
    )
    .forEach(context.delete)
    try context.fetch(
      FetchDescriptor<Bank>()
    )
    .forEach(context.delete)
    defaults.removePersistentDomain(
      forName: testSuite
    )
    let fresh = offline(screen, defaults)
    screen.prepare(defaults, now: .now)
    if let sample = screen.sample {
      SeedData.insert(into: context, sample)
    }
    try context.save()
    return fresh
  }

  /// UI tests' widget feed for `screen`:
  /// a file of their own, apart from the
  /// phone's, or the screen's.
  static func feed(
    for screen: ScreenID
  ) -> FeedWriter {
    FeedWriter(
      store: screen.feedFile ?? scratch
    )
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

  /// UI tests' widget feed file.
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
