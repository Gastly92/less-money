import SwiftData
import SwiftUI

/// The Home Screen widget's settings: show
/// transactions (off by default, so nothing
/// private shows until asked), hide payees
/// and amounts, and a preview of what it
/// shows. A sample purchase shows it
/// update. If a more private setting
/// couldn't be applied, it says so and
/// offers to try again.
struct WidgetSettingsView: View {
  @Environment(\.modelContext)
  private var context
  @Environment(\.now)
  private var now
  @Query private var entries: [Entry]
  @AppStorage private var isOn: Bool
  @AppStorage private var hides: Bool
  @AppStorage private var unsaved: Bool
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
  }

  var body: some View {
    Form {
      if unsaved {
        warning
      }
      settings
      Section("Preview") {
        FeedView(feed: preview, now: now)
      }
      Section {
        Button(
          "Add a sample purchase",
          action: addPurchase
        )
      } footer: {
        Text("To see the widget update.")
      }
    }
    .navigationTitle("Widget")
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
        While off, the widget shows no \
        transactions, and none are saved \
        for it. Changes apply at once; iOS \
        redraws the widget shortly after.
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
      now: now
    )
  }

  private func retry() {
    let saved = writer.save { preview }
    unsaved = saved.warns(unsaved)
  }

  private func addPurchase() {
    SeedData.purchase(in: context, at: now)
  }
}
