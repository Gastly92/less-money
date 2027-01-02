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
/// warning.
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
  @State private var isUnsaved: Bool

  /// `isUnsaved` is for pictures of a
  /// nickname that couldn't be saved.
  init(isUnsaved: Bool = false) {
    _isUnsaved = State(
      initialValue: isUnsaved
    )
  }

  var body: some View {
    Form {
      if isUnsaved {
        warning
      }
      ForEach(accounts) { account in
        Section {
          AccountRow(
            account: account, now: now
          )
          NicknameField(
            account: account,
            isUnsaved: $isUnsaved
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

  private var warning: some View {
    Label(
      """
      That nickname couldn't be saved. \
      Change it to try again.
      """,
      systemImage:
        "exclamationmark.triangle"
    )
    .foregroundStyle(.orange)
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
