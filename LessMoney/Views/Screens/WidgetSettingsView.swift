import SwiftData
import SwiftUI

/// The Home Screen widget's settings: show
/// transactions (off by default, so nothing
/// private shows until asked), hide payees
/// and amounts, and a preview of both
/// widgets. If a more private setting
/// couldn't be applied, it says so and
/// offers to try again.
struct WidgetSettingsView: View {
  @Environment(\.now)
  private var now
  @Query private var entries: [Entry]
  @Query private var accounts: [Account]
  @AppStorage private var isOn: Bool
  @AppStorage private var hides: Bool
  @AppStorage private var unsaved: Bool
  /// How the last refresh went, and when
  /// one last got every bank up to date.
  @AppStorage private var result: String
  @AppStorage private var synced: Double
  private let writer: FeedWriter

  init(
    defaults: UserDefaults,
    writer: FeedWriter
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
  }

  var body: some View {
    Form {
      if unsaved {
        warning
      }
      settings
      Section("Preview") {
        FeedView(feed: preview, now: now)
        MonthView(feed: preview, now: now)
      }
    }
    .navigationTitle("Widget")
    .navigationBarTitleDisplayMode(.inline)
  }

  private var settings: some View {
    Section {
      Toggle(
        "Show transactions",
        isOn: $isOn
      )
      if isOn {
        Toggle(
          "Hide payees and amounts",
          isOn: $hides
        )
      }
    } footer: {
      Text("""
        While off, the widgets show no \
        transactions or totals, and none \
        are saved for them. Changes apply \
        at once; iOS redraws the widgets \
        shortly after.
        """)
    }
  }

  private var warning: some View {
    Section {
      Label(
        """
        The widget couldn't be updated, so \
        it may still show what you hid.
        """,
        systemImage:
          "exclamationmark.triangle"
      )
      .foregroundStyle(.orange)
      Button("Try again", action: retry)
    }
  }

  private var preview: WidgetFeed {
    .make(
      from: entries,
      isOn: isOn,
      hidesDetails: hides,
      now: now,
      accounts: accounts
    )
    .after(refresh: result, good: synced)
  }

  private func retry() {
    let saved = writer.save { preview }
    unsaved = saved.warns(unsaved)
  }
}
