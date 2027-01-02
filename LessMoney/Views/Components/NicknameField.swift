import SwiftData
import SwiftUI

/// Where an account's nickname is typed,
/// saved with each change
/// (`NicknameDraft`). One that couldn't
/// be saved gets a warning under it,
/// which stays until a change to this
/// one is saved.
struct NicknameField: View {
  @Environment(\.modelContext)
  private var context
  @State private var draft: NicknameDraft
  private let account: Account

  /// `isUnsaved` is for pictures of a
  /// nickname that couldn't be saved.
  init(account: Account, isUnsaved: Bool) {
    self.account = account
    _draft = State(
      initialValue: NicknameDraft(
        account, isUnsaved: isUnsaved
      )
    )
  }

  var body: some View {
    TextField("Nickname", text: $draft.text)
      .testID("nickname")
      .onChange(of: draft.text) {
        draft.save(to: account) {
          try context.save()
        }
      }
    if draft.isUnsaved {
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
  }
}
