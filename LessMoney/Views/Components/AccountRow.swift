import SwiftUI

/// One account: its nickname, or else the
/// bank's name for it, which shows under
/// a nickname; where its data came from
/// and when, and its balance. Marks a
/// balance that's out of date.
struct AccountRow: View {
  private static let time:
    Date.FormatStyle = .dateTime
      .month().day().hour().minute()

  @Environment(\.dynamicTypeSize)
  private var size
  let account: Account
  /// To tell whether the balance is out of
  /// date.
  let now: Date

  init(account: Account, now: Date) {
    self.account = account
    self.now = now
  }

  var body: some View {
    let layout = RowLayout.of(size)
    layout {
      VStack(
        alignment: .leading,
        spacing: 2
      ) {
        Text(account.title)
          .testID("bankText")
        details
      }
      .fullWidth(.leading)
      balance
        .layoutPriority(1)
    }
  }

  @ViewBuilder
  private var details: some View {
    Group {
      if let given = account.given {
        Text(given)
          .testID("bankText")
      }
      Text(account.source.label)
      if let asOf = account.asOf {
        Text(
          "As of \(asOf, format: Self.time)"
        )
      }
    }
    .font(.footnote)
    .foregroundStyle(.secondary)
    if Overview.isStale(
      account.asOf, now: now
    ) {
      Label(
        "Out of date",
        systemImage:
          "clock.badge.exclamationmark"
      )
      .font(.footnote)
      .foregroundStyle(.orange)
    }
  }

  @ViewBuilder
  private var balance: some View {
    if let value = account.balance {
      Text(
        value,
        format: .currency(
          code: account.currency
        )
      )
      .testID("amount")
    } else {
      Text("No balance")
        .foregroundStyle(.secondary)
    }
  }
}
