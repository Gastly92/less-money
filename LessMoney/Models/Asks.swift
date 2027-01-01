/// What came of asking the banks, over
/// every try of one refresh (`Refresher`'s
/// `retries`).
struct Asks {
  /// Banks asked, or that a try whose
  /// answer was lost or an error may have
  /// asked: Plaid may be fetching theirs.
  private var reached: Set<String> = []
  /// Banks the backend says it asked.
  private var sure: Set<String> = []
  /// Banks that couldn't be asked.
  private var missed: Set<String> = []
  /// Whether a try got no answer, and
  /// whether the last one did.
  private var lost = false
  private var unanswered = false

  /// Whether a bank was, or may have been,
  /// asked, so refreshes should follow.
  var asked: Bool { !reached.isEmpty }

  /// Whether a bank couldn't be asked, as
  /// far as is known.
  var failed: Bool {
    unanswered
      || !missed.isSubset(of: sure)
  }

  /// A try that got no answer.
  mutating func lose() {
    lost = true
    unanswered = true
  }

  /// Adds a try's answer; true if a bank is
  /// worth asking again. One that wants its
  /// sign-in isn't, nor one the backend
  /// skips as asked just now. Skipped after
  /// a lost answer, it's taken as asked;
  /// after an error, it may have been, but
  /// still counts as missed.
  mutating func add(
    _ reply: AskReply
  ) -> Bool {
    unanswered = false
    var again = false
    for bank in reply.items {
      let item = bank.item
      if let error = bank.error {
        missed.insert(item)
        again = again
          || error == "unavailable"
          && !sure.contains(item)
      } else if bank.asked {
        sure.insert(item)
        reached.insert(item)
      } else if lost
        || missed.contains(item) {
        reached.insert(item)
      }
    }
    return again
  }
}
