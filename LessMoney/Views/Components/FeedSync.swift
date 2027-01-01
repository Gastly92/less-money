import SwiftData
import SwiftUI

/// Keeps the widget's feed in step with the
/// transactions, the widget settings and
/// how the last refresh went: saves it
/// when the app opens and after each
/// change. Draws nothing.
struct FeedSync: View {
  @Query private var entries: [Entry]
  @Query private var accounts: [Account]
  @AppStorage private var isOn: Bool
  @AppStorage private var hides: Bool
  @AppStorage private var unsaved: Bool
  /// How the last refresh went, and when
  /// one last got every bank up to date.
  @AppStorage private var result: String
  @AppStorage private var synced: Double
  /// Which saved token it's for.
  @AppStorage private var setup: String
  @Environment(\.now)
  private var now
  private let writer: FeedWriter

  init(
    writer: FeedWriter,
    defaults: UserDefaults
  ) {
    self.writer = writer
    _isOn = AppStorage(
      wrappedValue: false,
      WidgetFeed.onKey,
      store: defaults
    )
    _hides = AppStorage(
      wrappedValue: false,
      WidgetFeed.hidesKey,
      store: defaults
    )
    _unsaved = AppStorage(
      wrappedValue: false,
      WidgetFeed.unsavedKey,
      store: defaults
    )
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: defaults
    )
    _synced = AppStorage(
      wrappedValue: 0,
      SyncResult.doneKey,
      store: defaults
    )
    _setup = AppStorage(
      wrappedValue: "",
      WidgetFeed.setupKey,
      store: defaults
    )
  }

  var body: some View {
    // Compared without the time, which
    // changes on every draw.
    Color.clear.onChange(
      of: feed(at: .distantPast),
      initial: true
    ) {
      unsaved = writer.save {
        feed(at: now)
      }
      .warns(unsaved)
    }
  }

  private func feed(
    at date: Date
  ) -> WidgetFeed {
    .make(
      from: entries,
      isOn: isOn,
      hidesDetails: hides,
      now: date,
      accounts: accounts,
      day: now
    )
    .after(refresh: result, good: synced)
    .tagged(setup)
  }
}
