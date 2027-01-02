import SwiftUI

/// The Settings tab: linking banks
/// (`BankView`), the accounts' nicknames
/// (`AccountsView`) and the Home Screen
/// widget (`WidgetSettingsView`).
struct SettingsView: View {
  private let defaults: UserDefaults
  private let writer: FeedWriter
  private let refresher: Refresher

  /// `defaults` hold the widget's
  /// settings.
  init(
    defaults: UserDefaults,
    writer: FeedWriter,
    refresher: Refresher
  ) {
    self.defaults = defaults
    self.writer = writer
    self.refresher = refresher
  }

  var body: some View {
    List {
      NavigationLink(
        destination: BankView(
          refresher: refresher
        )
      ) {
        Label(
          "Bank",
          systemImage: "building.columns"
        )
      }
      NavigationLink(
        destination: AccountsView()
      ) {
        Label(
          "Accounts",
          systemImage: "creditcard"
        )
      }
      NavigationLink(
        destination: WidgetSettingsView(
          defaults: defaults,
          writer: writer
        )
      ) {
        Label(
          "Widget",
          systemImage: "rectangle.3.group"
        )
      }
    }
    .navigationTitle("Settings")
    .navigationBarTitleDisplayMode(.inline)
  }
}
