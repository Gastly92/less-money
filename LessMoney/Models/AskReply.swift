/// The backend's answer to `POST
/// /api/refresh`: for each linked bank,
/// whether Plaid was asked to fetch its
/// newest transactions.
struct AskReply: Decodable {
  struct Bank: Decodable {
    /// False for a bank asked a few
    /// minutes ago, or one that failed.
    let asked: Bool
    /// Whether asking failed: the bank
    /// wants its sign-in, or Plaid or
    /// its token couldn't be reached.
    let failed: Bool

    init(from decoder: any Decoder) throws {
      let box = try decoder.container(
        keyedBy: Key.self
      )
      asked = try box.decodeIfPresent(
        Bool.self, forKey: .asked
      ) ?? false
      failed = box.contains(.error)
    }
  }

  private enum Key: CodingKey {
    case asked, error
  }

  let items: [Bank]

  /// Whether any bank was asked.
  var asked: Bool {
    items.contains(where: \.asked)
  }

  /// Whether asking any bank failed.
  var failed: Bool {
    items.contains(where: \.failed)
  }
}
