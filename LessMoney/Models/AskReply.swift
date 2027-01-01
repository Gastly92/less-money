/// The backend's answer to `POST
/// /api/refresh`: for each linked bank,
/// whether Plaid was asked to fetch its
/// newest transactions.
struct AskReply: Decodable {
  struct Bank: Decodable {
    let item: String
    /// False for a bank asked a few
    /// minutes ago, or one that failed.
    let asked: Bool
    /// Why asking failed: `reconnect`
    /// (the bank wants its sign-in) or
    /// `unavailable` (Plaid or its token
    /// couldn't be reached).
    let error: String?

    init(from decoder: any Decoder) throws {
      let box = try decoder.container(
        keyedBy: Key.self
      )
      item = try box.decode(
        String.self, forKey: .item
      )
      asked = try box.decodeIfPresent(
        Bool.self, forKey: .asked
      ) ?? false
      error = try box.decodeIfPresent(
        String.self, forKey: .error
      )
    }
  }

  private enum Key: CodingKey {
    case item, asked, error
  }

  let items: [Bank]
}
