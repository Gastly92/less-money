import Foundation
import SwiftData

/// Up to 0.5.0, the empty overview offered
/// made-up accounts. The app no longer has
/// them, so each launch deletes any that
/// were saved, with their transactions.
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
    let found = (try? context.fetch(samples))
      ?? []
    for account in found {
      context.delete(account)
    }
    try? context.save()
  }
}
