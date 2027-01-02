import SwiftData
import SwiftUI

/// Where an account's nickname is typed,
/// saved with each change
/// (`Account.rename`). `isUnsaved` says
/// whether the last one couldn't be.
struct NicknameField: View {
  @Environment(\.modelContext)
  private var context
  @State private var text: String
  @Binding private var isUnsaved: Bool
  private let account: Account

  init(
    account: Account,
    isUnsaved: Binding<Bool>
  ) {
    self.account = account
    _text = State(
      initialValue: account.nickname
    )
    _isUnsaved = isUnsaved
  }

  var body: some View {
    TextField("Nickname", text: $text)
      .testID("nickname")
      .onChange(of: text) {
        let saved = account.rename(
          to: text
        ) {
          try context.save()
        }
        isUnsaved = !saved
      }
  }
}
