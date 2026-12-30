import SwiftData
import SwiftUI

/// The row in a list that flags linked
/// banks: one that wants its sign-in, or a
/// refresh that failed or still waits for
/// transactions, so what the list shows
/// may be short. Nothing when all is well.
struct BankNotice: View {
  @Query private var accounts: [Account]
  @Query private var banks: [Bank]
  /// How the last refresh went.
  @AppStorage private var result: String
  @AppStorage private var unasked: Bool

  /// `defaults` hold how the last refresh
  /// went.
  init(defaults: UserDefaults) {
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: defaults
    )
    _unasked = AppStorage(
      wrappedValue: false,
      SyncResult.unaskedKey,
      store: defaults
    )
  }

  var body: some View {
    let status = BankStatus(
      banks: banks,
      accounts: accounts,
      result: result,
      unasked: unasked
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
