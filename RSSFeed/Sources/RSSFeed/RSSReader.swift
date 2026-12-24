import Foundation

/// Reads RSS feeds, of any version whose root is `rss`.
public struct RSSReader: Sendable {
    public init() {}

    /// Whether the data is an RSS feed. Looks at the root element only.
    public func canRead(_ data: Data) -> Bool {
        let parser = RSSParser(stopsAtRoot: true)
        try? parser.parse(data)
        return parser.isRSS
    }

    /// The feed in the data. `url` is where the data came from: it makes relative links absolute.
    public func read(_ data: Data, from url: URL) throws(FeedError) -> Feed {
        let parser = RSSParser()
        try parser.parse(data)

        let dates = DateReader()
        var ids: Set<String> = []
        return Feed(
            title: parser.channel.all(.title, plainText).first,
            website: parser.channel.all(.link) { webLink($0, from: url) }.first,
            items: parser.items.compactMap { FeedItem($0, from: url, dates: dates) }.filter { ids.insert($0.id).inserted }
        )
    }
}
