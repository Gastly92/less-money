import SwiftData
import SwiftUI

/// Every account, each with a nickname to
/// type, which then shows in place of the
/// bank's name across the app and beside
/// the account's transactions in the
/// widget. The bank's name stays, under
/// the nickname, and shows alone again
/// once the nickname is cleared. One that
/// couldn't be saved is put back, with a
/// warning under its own field.
struct AccountsView: View {
  @Environment(\.now)
  private var now
  /// By the bank's name, so none moves
  /// while its nickname is typed.
  @Query(
    sort: [
      SortDescriptor(\Account.name),
      SortDescriptor(\Account.sourceID),
    ]
  )
  private var accounts: [Account]
  private let unsaved: String?

  /// `unsaved` is the source's ID of an
  /// account whose nickname couldn't be
  /// saved, for pictures.
  init(unsaved: String? = nil) {
    self.unsaved = unsaved
  }

  var body: some View {
    Form {
      ForEach(accounts) { account in
        Section {
          AccountRow(
            account: account, now: now
          )
          NicknameField(
            account: account,
            isUnsaved:
              account.sourceID == unsaved
          )
        }
      }
      if !accounts.isEmpty {
        note
      }
    }
    .overlay {
      if accounts.isEmpty {
        empty
      }
    }
    .navigationTitle("Accounts")
    .navigationBarTitleDisplayMode(.inline)
  }

  private var note: some View {
    Text("""
      A nickname shows in place of the \
      bank's name in Less Money, and \
      beside the account's transactions \
      in the widget unless it hides \
      details. Clear it to go back to \
      the bank's name.
      """)
    .font(.footnote)
    .foregroundStyle(.secondary)
  }

  /// No accounts: where they come from.
  private var empty: some View {
    ContentUnavailableView(
      "No accounts yet",
      systemImage: "creditcard",
      description: Text("""
        Accounts show here once a bank \
        is linked.
        """)
    )
  }
}
