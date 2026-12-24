import Foundation

/// The JSON of a feed, with only what the reader uses. Each value is read on its own: one that is missing, broken or of another type is
/// nil, and the rest of the feed is fine.
struct FeedJSON: Decodable {
    let version: String?
    let title: String?

    private enum Key: String, CodingKey { case version, title }

    /// Throws only when the JSON isn't an object.
    init(from decoder: any Decoder) throws {
        let feed = try decoder.container(keyedBy: Key.self)
        version = feed.text(.version)
        title = feed.text(.title)
    }
}

extension KeyedDecodingContainer {
    fileprivate func text(_ key: Key) -> String? { try? decode(String.self, forKey: key) }
}
