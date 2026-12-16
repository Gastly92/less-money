import SwiftData
import SwiftUI

/// Linking banks: the backend's address and
/// the app token (kept in the Keychain), a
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
  /// The token being typed.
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
      TextField(
        "Backend address",
        text: $address
      )
      .keyboardType(.URL)
      .textInputAutocapitalization(.never)
      .autocorrectionDisabled()
      if hasToken {
        Button(
          "Remove token",
          role: .destructive,
          action: removeToken
        )
      } else {
        SecureField(
          "App token",
          text: $token
        )
        Button(
          "Save token",
          action: saveToken
        )
        .disabled(token.isEmpty)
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
        Keychain. Banks are linked and \
        removed on the setup page.
        """)
    }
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
    hasToken = refresher.save(token: token)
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
