// Every reader has a copy of this file. Keep them all the same.
import Foundation

/// What one feed holds.
public struct Feed: Hashable, Sendable {
    /// Plain text, on one line.
    public var title: String?
    /// The website that the feed belongs to.
    public var website: URL?
    /// In the order of the feed. No two have the same ID.
    public var items: [FeedItem]

    public init(title: String? = nil, website: URL? = nil, items: [FeedItem] = []) {
        self.title = title
        self.website = website
        self.items = items
    }
}

/// One entry of a feed, such as an article or a release.
public struct FeedItem: Identifiable, Hashable, Sendable {
    /// The feed's own ID of the item. For an item without one, the reader makes it from the link, the date and the title.
    public var id: String
    /// Plain text, on one line. Some feeds have none, such as those of Mastodon and Bluesky.
    public var title: String?
    /// Always `http` or `https`.
    public var link: URL?
    public var author: String?
    public var publishedAt: Date?
    /// The only date in some feeds, such as the releases of a GitHub repository.
    public var updatedAt: Date?
    /// HTML, as the feed sent it. Nothing in it was removed or made safe. Plain text in a JSON Feed becomes HTML.
    public var summary: String?
    /// HTML, as the feed sent it. Nothing in it was removed or made safe. Plain text in a JSON Feed becomes HTML.
    public var content: String?

    public init(
        id: String, title: String? = nil, link: URL? = nil, author: String? = nil, publishedAt: Date? = nil,
        updatedAt: Date? = nil, summary: String? = nil, content: String? = nil
    ) {
        self.id = id
        self.title = title
        self.link = link
        self.author = author
        self.publishedAt = publishedAt
        self.updatedAt = updatedAt
        self.summary = summary
        self.content = content
    }
}

/// Why a feed could not be read.
public enum FeedError: Error, Hashable, Sendable {
    /// The data is not a feed in the format of this package.
    case wrongFormat
    /// The XML has an error on this line. Only RSSFeed and AtomFeed throw it.
    case brokenXML(line: Int)
    /// The JSON has an error on this line. Only JSONFeed throws it.
    case brokenJSON(line: Int)
}
