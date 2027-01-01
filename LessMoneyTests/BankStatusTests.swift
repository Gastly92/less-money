@testable import LessMoney
import XCTest

/// What the Bank screen and the overview
/// say about linked banks.
@MainActor
final class BankStatusTests: XCTestCase {
  private func account(
    _ name: String,
    bank: String
  ) -> Account {
    let made = Account(
      name: name,
      kind: .checking,
      balance: 1,
      asOf: nil,
      source: .plaid
    )
    made.bankID = bank
    return made
  }

  private func bank(
    _ id: String,
    signIn: Bool
  ) -> Bank {
    let made = Bank(itemID: id)
    made.needsSignIn = signIn
    return made
  }

  func testSignInNamesItsAccounts() {
    let status = BankStatus(
      banks: [
        bank("b0", signIn: true),
        bank("b1", signIn: false),
      ],
      accounts: [
        account("Zeta", bank: "b0"),
        account("Alpha", bank: "b0"),
        account("Other", bank: "b1"),
      ],
      result: "failed"
    )
    XCTAssertTrue(status.needsSignIn)
    XCTAssertEqual(
      status.signIn, ["Alpha", "Zeta"]
    )
    // Signing in comes first.
    XCTAssertEqual(
      status.alert,
      "A linked bank wants you to sign in "
        + "again."
    )
  }

  func testResults() {
    let failed = BankStatus(
      banks: [],
      accounts: [],
      result: "failed"
    )
    XCTAssertFalse(failed.needsSignIn)
    XCTAssertEqual(
      failed.problem,
      "Couldn't refresh. Showing what's "
        + "saved."
    )
    let refused = BankStatus(
      banks: [],
      accounts: [],
      result: "refused"
    )
    // The user has to act on this one; a
    // failed refresh is only in the line
    // under the title.
    XCTAssertNil(failed.alert)
    XCTAssertNotNil(refused.alert)
    XCTAssertEqual(
      refused.problem,
      "The backend didn't accept the "
        + "token. Save it again."
    )
    for fine in ["done", "", "later"] {
      let status = BankStatus(
        banks: [],
        accounts: [],
        result: fine
      )
      XCTAssertNil(status.alert)
    }
  }

  /// Asking the banks: a note while their
  /// answer is awaited, and a problem if
  /// one couldn't be asked.
  func testAsking() {
    let expected: [String: String?] = [
      "done":
        "Couldn't ask every bank for new "
        + "transactions. Showing what "
        + "Plaid already has.",
      "preparing":
        "Couldn't ask every bank for new "
        + "transactions, and Plaid is "
        + "still getting a new bank's. "
        + "Refresh again in a minute.",
      "failed":
        "Couldn't refresh. Showing "
        + "what's saved.",
      "": nil,
    ]
    for (result, problem) in expected {
      let status = BankStatus(
        banks: [],
        accounts: [],
        result: result,
        unasked: true
      )
      XCTAssertEqual(
        status.problem, problem
      )
    }
    let preparing = BankStatus(
      banks: [],
      accounts: [],
      result: "preparing"
    )
    XCTAssertEqual(
      preparing.problem,
      "Plaid is still getting the "
        + "transactions. Refresh again in "
        + "a minute."
    )
  }

  /// The screens say a refresh is going
  /// while the banks are asked and the
  /// first one runs, not through those
  /// that follow.
  func testIsRefreshing() {
    for phase in ["asking", "refreshing"] {
      XCTAssertTrue(
        AskPhase.isRefreshing(phase)
      )
    }
    for phase in ["asked", ""] {
      XCTAssertFalse(
        AskPhase.isRefreshing(phase)
      )
    }
  }

  /// What went wrong waits for a refresh
  /// under way, which may put it right; a
  /// sign-in doesn't.
  func testNoProblemWhileRefreshing() {
    for (phase, isShown) in [
      "refreshing": false, "asking": false,
      "asked": true, "": true,
    ] {
      let status = BankStatus(
        banks: [],
        accounts: [],
        result: "failed",
        unasked: true,
        phase: phase
      )
      XCTAssertEqual(
        status.problem != nil, isShown
      )
    }
    let stuck = BankStatus(
      banks: [bank("b0", signIn: true)],
      accounts: [],
      result: "failed",
      phase: "refreshing"
    )
    XCTAssertNotNil(stuck.alert)
    XCTAssertNil(stuck.problem)
  }

  func testLastRefresh() {
    let never = BankStatus(
      banks: [],
      accounts: [],
      result: "done"
    )
    XCTAssertNil(never.lastRefresh)
    let now = TestScreens.now
    let done = BankStatus(
      banks: [],
      accounts: [],
      result: "done",
      syncedAt: now
        .timeIntervalSinceReferenceDate
    )
    let style: Date.FormatStyle = .dateTime
      .month().day().hour().minute()
    let time = now.formatted(style)
    XCTAssertEqual(
      done.lastRefresh,
      "Last refreshed \(time)"
    )
  }

  func testAddress() {
    let good = [
      "https://app.example",
      " https://app.example/ \n",
    ]
    for text in good {
      XCTAssertEqual(
        BankStatus.url(text)?.host(),
        "app.example"
      )
    }
    let bad = [
      "", "app.example", "https://",
      "http://app.example",
    ]
    for text in bad {
      XCTAssertNil(BankStatus.url(text))
      XCTAssertFalse(
        BankStatus.canSave("t0", for: text)
      )
    }
    XCTAssertTrue(
      BankStatus.canSave("t0", for: good[0])
    )
    XCTAssertFalse(
      BankStatus.canSave("", for: good[0])
    )
    XCTAssertEqual(
      BankStatus.setupPage?.absoluteString,
      "https://gastly92.github.io"
        + "/less-money/link.html"
    )
  }
}
