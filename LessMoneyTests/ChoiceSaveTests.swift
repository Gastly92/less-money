@testable import LessMoney
import SwiftData
import XCTest

/// Saving how the user chose to count a
/// transaction, and what's left when that
/// fails.
@MainActor
final class ChoiceSaveTests: XCTestCase,
  SyncTesting {
  private func entry(
    _ context: ModelContext
  ) throws -> Entry {
    try apply(
      [
        SyncPages.page(
          accounts: [
            SyncPages.account("a0"),
          ],
          added: [SyncPages.entry("t0")]
        ),
      ],
      in: context
    )
    return try XCTUnwrap(
      entries(context).first
    )
  }

  func testChoiceAndAutomaticSave() throws {
    let context = try context()
    let entry = try entry(context)
    for choice in [Counted.ignored, nil] {
      let unsaved = entry.count(
        as: choice
      ) {
        try context.save()
      }
      XCTAssertNil(unsaved)
      XCTAssertEqual(entry.choice, choice)
      XCTAssertFalse(context.hasChanges)
    }
  }

  /// A failed save puts back the old
  /// choice, keeps others' unsaved changes,
  /// and can be tried again.
  func testFailureRestoresChoice() throws {
    let context = try context()
    let entry = try entry(context)
    entry.choice = .income
    entry.payee = "Synced"
    for choice in [Counted.ignored, nil] {
      let unsaved = entry.count(
        as: choice
      ) {
        throw CocoaError(
          .fileWriteOutOfSpace
        )
      }
      XCTAssertNotNil(unsaved)
      XCTAssertEqual(unsaved?.choice, choice)
      XCTAssertEqual(entry.choice, .income)
      XCTAssertEqual(entry.payee, "Synced")
    }
    let again = entry.count(as: .ignored) {
      try context.save()
    }
    XCTAssertNil(again)
    XCTAssertEqual(entry.choice, .ignored)
  }
}
