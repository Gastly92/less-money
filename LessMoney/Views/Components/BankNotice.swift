import SwiftData
import SwiftUI

/// The row in a list that flags linked
/// banks: one that wants its sign-in, or a
/// token that wasn't accepted, so what the
/// list shows may be short. Nothing when
/// neither needs the user: how the last
/// refresh went is under the title
/// (`statusTitle`).
struct BankNotice: View {
  @Query private var accounts: [Account]
  @Query private var banks: [Bank]
  /// How the last refresh went.
  @AppStorage private var result: String
  /// Where a refresh stands.
  @AppStorage private var phase: String

  /// `defaults` hold how the last refresh
  /// went.
  init(defaults: UserDefaults) {
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: defaults
    )
    _phase = AppStorage(
      wrappedValue: "",
      AskPhase.key,
      store: defaults
    )
  }

  var body: some View {
    let status = BankStatus(
      banks: banks,
      accounts: accounts,
      result: result,
      phase: phase
    )
    if let alert = status.alert {
      Label(
        alert,
        systemImage:
          "exclamationmark.triangle"
      )
      .foregroundStyle(.orange)
    }
  }
}
