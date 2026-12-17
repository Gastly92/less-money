@testable import LessMoney
import SwiftData
import XCTest

/// Sync tests' store and helpers: pages
/// applied on a fixed day in UTC, and
/// what's stored, by source ID.
@MainActor
protocol SyncTesting {}

/// Every sync test's store, kept for the
/// whole run: a context whose container
/// was freed crashes.
@MainActor
private enum SyncStores {
  static var kept: [ModelContainer] = []
}

extension SyncTesting {
  var now: Date { TestScreens.now }

  var utc: Calendar {
    var calendar = Calendar(
      identifier: .gregorian
    )
    calendar.timeZone = .gmt
    return calendar
  }

  func context() throws -> ModelContext {
    let opened = try AppStore.open(
      inMemory: true
    )
    SyncStores.kept.append(opened)
    return opened.mainContext
  }

  /// Applies one reply on its own: a run
  /// it doesn't end is dropped.
  @discardableResult
  func apply(
    _ pages: [[String: Any]],
    in context: ModelContext
  ) throws -> Syncing.Round {
    var staged = Syncing.Staged()
    return try apply(
      pages, in: context, staged: &staged
    )
  }

  /// Applies a reply of a refresh whose
  /// unfinished runs are `staged`.
  @discardableResult
  func apply(
    _ pages: [[String: Any]],
    in context: ModelContext,
    staged: inout Syncing.Staged
  ) throws -> Syncing.Round {
    try Syncing.apply(
      SyncPages.reply(pages),
      staged: &staged,
      in: context,
      now: now,
      calendar: utc
    )
  }

  func accounts(
    _ context: ModelContext
  ) throws -> [Account] {
    try context.fetch(
      FetchDescriptor<Account>(
        sortBy: [SortDescriptor(\.sourceID)]
      )
    )
  }

  func entries(
    _ context: ModelContext
  ) throws -> [Entry] {
    try context.fetch(
      FetchDescriptor<Entry>(
        sortBy: [SortDescriptor(\.sourceID)]
      )
    )
  }

  func bank(
    _ context: ModelContext
  ) throws -> Bank {
    try XCTUnwrap(
      context.fetch(
        FetchDescriptor<Bank>()
      ).first
    )
  }
}
