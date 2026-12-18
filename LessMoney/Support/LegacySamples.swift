import Foundation
import SwiftData

/// Up to 0.5.0, the app could save made-up
/// data: sample accounts the empty overview
/// offered, and purchases the Widget
/// screen's "Add a sample purchase" put on
/// the first account by name, which could
/// be a linked one. The app no longer makes
/// either, so they're deleted, leaving
/// every bank transaction alone.
@MainActor
enum LegacySamples {
  static func clear(
    from context: ModelContext
  ) {
    let sample = AccountSource.sample
      .rawValue
    let samples = FetchDescriptor<Account>(
      predicate: #Predicate {
        $0.sourceRaw == sample
      }
    )
    let maybe = FetchDescriptor<Entry>(
      predicate: #Predicate {
        $0.sourceID.starts(with: "p")
      }
    )
    let accounts =
      (try? context.fetch(samples)) ?? []
    let bought =
      (try? context.fetch(maybe)) ?? []
    for account in accounts {
      context.delete(account)
    }
    for entry in bought
    where isPurchase(entry) {
      context.delete(entry)
    }
    try? context.save()
  }

  /// Whether `entry` is such a purchase:
  /// $6.50 spent, with an ID of "p" and the
  /// time it was added. Plaid's IDs never
  /// have a point.
  static func isPurchase(
    _ entry: Entry
  ) -> Bool {
    let price = Decimal(-650) / 100
    let id = /p[0-9]+\.[0-9]+/
    return entry.amount == price
      && entry.sourceID.wholeMatch(of: id)
        != nil
  }
}
