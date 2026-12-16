import SwiftData
import SwiftUI

/// Linking banks: the backend's address and
/// the app token, saved together (the token
/// in the Keychain) and changed only by
/// removing the token, a
/// link to the setup page in Safari where
/// banks are linked, banks that want their
/// sign-in again, and a refresh on demand.
struct BankView: View {
  @Environment(\.modelContext)
  private var context
  @Environment(\.now)
  private var now
  @Query(sort: \Account.name)
  private var accounts: [Account]
  @Query private var banks: [Bank]
  @AppStorage private var address: String
  @AppStorage private var result: String
  @AppStorage private var syncedAt: Double
  /// The address and token being typed.
  @State private var draft: String
  @State private var token = ""
  @State private var hasToken: Bool
  private let refresher: Refresher

  init(refresher: Refresher) {
    self.refresher = refresher
    let defaults = refresher.defaults
    _address = AppStorage(
      wrappedValue: "",
      BankStatus.addressKey,
      store: defaults
    )
    _result = AppStorage(
      wrappedValue: "",
      SyncResult.key,
      store: defaults
    )
    _syncedAt = AppStorage(
      wrappedValue: 0,
      SyncResult.timeKey,
      store: defaults
    )
    _draft = State(
      initialValue: defaults.string(
        forKey: BankStatus.addressKey
      ) ?? ""
    )
    _hasToken = State(
      initialValue: refresher.hasToken
    )
  }

  var body: some View {
    let status = BankStatus(
      banks: banks,
      accounts: accounts,
      result: result,
      syncedAt: syncedAt
    )
    Form {
      if status.needsSignIn {
        signIn(status)
      }
      backend
      refreshing(status)
    }
    .navigationTitle("Bank")
  }

  private func signIn(
    _ status: BankStatus
  ) -> some View {
    Section {
      Label(
        """
        Sign in to your bank again on the \
        setup page to keep these accounts \
        up to date.
        """,
        systemImage:
          "exclamationmark.triangle"
      )
      .foregroundStyle(.orange)
      ForEach(status.signIn, id: \.self) {
        Text($0)
      }
    }
  }

  private var backend: some View {
    Section {
      if hasToken {
        Text("Token saved for \(address)")
        Button(
          "Remove token",
          role: .destructive,
          action: removeToken
        )
      } else {
        pairing
      }
      if let page = BankStatus.setupPage {
        Link(
          "Link banks in Safari",
          destination: page
        )
      }
    } header: {
      Text("Backend")
    } footer: {
      Text("""
        The token stays in this iPhone's \
        Keychain and goes only to the \
        address it was saved for. To \
        change the address, remove the \
        token. Banks are linked and removed \
        on the setup page.
        """)
    }
  }

  /// The address and token to save
  /// together.
  @ViewBuilder
  private var pairing: some View {
    TextField(
      "Backend address",
      text: $draft
    )
    .keyboardType(.URL)
    .textInputAutocapitalization(.never)
    .autocorrectionDisabled()
    SecureField(
      "App token",
      text: $token
    )
    Button(
      "Save token",
      action: saveToken
    )
    .disabled(
      !BankStatus.canSave(
        token, for: draft
      )
    )
  }

  private func refreshing(
    _ status: BankStatus
  ) -> some View {
    Section {
      if let problem = status.problem {
        Label(
          problem,
          systemImage:
            "exclamationmark.triangle"
        )
        .foregroundStyle(.orange)
      }
      if let last = status.lastRefresh {
        Text(last)
      }
      Button("Refresh now", action: refresh)
        .disabled(!hasToken)
    } footer: {
      Text("""
        Less Money also refreshes each time \
        you open it.
        """)
    }
  }

  private func saveToken() {
    hasToken = refresher.save(
      token: token, address: draft
    )
    if hasToken {
      token = ""
      refresh()
    }
  }

  private func removeToken() {
    refresher.removeToken()
    hasToken = false
  }

  private func refresh() {
    Task {
      await refresher.run(
        in: context, now: now
      )
    }
  }
}
