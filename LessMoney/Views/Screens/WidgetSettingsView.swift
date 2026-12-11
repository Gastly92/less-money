import SwiftData
import SwiftUI

/// The Home Screen widget's settings: show
/// transactions (off by default, so nothing
/// private shows until asked), hide payees
/// and amounts, and a preview of what it
/// shows. A sample purchase shows it
/// update.
struct WidgetSettingsView: View {
  @Environment(\.modelContext)
  private var context
  @Environment(\.now)
  private var now
  @Query private var entries: [Entry]
  @AppStorage private var isOn: Bool
  @AppStorage private var hides: Bool

  init(defaults: UserDefaults) {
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
  }

  var body: some View {
    Form {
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
          for it.
          """)
      }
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

  private var preview: WidgetFeed {
    .make(
      from: entries,
      isOn: isOn,
      hidesDetails: hides,
      now: now
    )
  }

  private func addPurchase() {
    SeedData.purchase(in: context, at: now)
  }
}
