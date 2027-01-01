import SwiftData
import SwiftUI

/// Linking banks: the backend's address and
/// the app token, saved together as one
/// Keychain record and changed only by
/// removing the token, a
/// link to the setup page in Safari where
/// banks are linked, banks that want their
/// sign-in again, and a refresh on demand
/// that also asks the banks for their
/// newest transactions.
struct BankView: View {
  @Environment(\.modelContext)
  private var context
  @Environment(\.now)
  private var now
  @Query(sort: \Account.name)
  private var accounts: [Account]
  @Query private var banks: [Bank]
  @AppStorage private var result: String
  @AppStorage private var syncedAt: Double
  @AppStorage private var unasked: Bool
  @AppStorage private var ask: String
  /// The address and token being typed.
  @State private var draft: String
  @State private var token = ""
  @State private var isSaved: Bool
  /// Asking whether to remove the token.
  @State private var isRemoving = false
  private let refresher: Refresher

  init(refresher: Refresher) {
    self.refresher = refresher
    let defaults = refresher.defaults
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
    _unasked = AppStorage(
      wrappedValue: false,
      SyncResult.unaskedKey,
      store: defaults
    )
    _ask = AppStorage(
      wrappedValue: "",
      AskPhase.key,
      store: defaults
    )
    let stored = refresher.pairing
    _draft = State(
      initialValue: stored?.address
        .absoluteString ?? ""
    )
    _isSaved = State(
      initialValue: stored != nil
    )
  }

  var body: some View {
    let status = BankStatus(
      banks: banks,
      accounts: accounts,
      result: result,
      syncedAt: syncedAt,
      unasked: unasked,
      phase: ask
    )
    Form {
      if status.needsSignIn {
        signIn(status)
      }
      backend
      refreshing(status)
    }
    .navigationTitle("Bank")
    .navigationBarTitleDisplayMode(.inline)
  }

  private var isRefreshing: Bool {
    AskPhase.isRefreshing(ask)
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
        Text($0).testID("bankText")
      }
    }
  }

  private var backend: some View {
    Section {
      if isSaved {
        Text("App token saved")
        remove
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

  /// Asks before removing the token.
  private var remove: some View {
    Button(
      "Remove token", role: .destructive
    ) {
      isRemoving = true
    }
    .confirmationDialog(
      "Remove the app token?",
      isPresented: $isRemoving,
      titleVisibility: .visible
    ) {
      Button(
        "Remove",
        role: .destructive,
        action: removeToken
      )
    } message: {
      Text("""
        Less Money can't refresh until you \
        enter it again. Accounts and \
        transactions already here stay.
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
      Button(action: refreshNow) {
        // In place, so nothing moves.
        if isRefreshing {
          Text("Refreshing…")
        } else {
          Text("Refresh now")
        }
      }
      .disabled(!isSaved || isRefreshing)
      .testID("refresh")
    } footer: {
      Text("""
        Less Money asks your banks for new \
        transactions when you pull down on \
        the overview, on Refresh now and \
        from the widget's refresh button, \
        at most once every few minutes.
        """)
    }
  }

  private func saveToken() {
    let kept = refresher.save(
      token: token, address: draft
    )
    if kept {
      token = ""
      refresh()
    }
    isSaved = refresher.pairing != nil
  }

  private func removeToken() {
    refresher.removeToken()
    isSaved = false
  }

  private func refresh() {
    Task {
      await refresher.run(
        in: context, now: now
      )
    }
  }

  private func refreshNow() {
    Task {
      await refresher.refreshNow(
        in: context, now: now
      )
    }
  }
}
