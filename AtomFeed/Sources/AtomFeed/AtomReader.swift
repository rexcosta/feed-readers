import Foundation

/// Reads Atom feeds.
public struct AtomReader: Sendable {
    public init() {}

    /// Whether the data is an Atom feed. Looks at the root element only.
    public func canRead(_ data: Data) -> Bool {
        FeedXML(data, rootOnly: true).feed != nil
    }

    /// The feed in the data. `url` is where the data came from: it makes relative links absolute.
    public func read(_ data: Data, from url: URL) throws(FeedError) -> Feed {
        let xml = FeedXML(data)
        guard let feed = xml.feed else { throw .wrongFormat }
        if let line = xml.errorLine { throw .brokenXML(line: line) }

        let base = feed.base(in: url)
        let author = feed.authorNames
        var ids: Set<String> = []
        let items = feed.all("entry")
            .compactMap { FeedItem(entry: $0, base: base, feedAuthor: author) }
            .filter { ids.insert($0.id).inserted }
        return Feed(title: feed.first("title")?.plainText, website: feed.webPage(base: base), items: items)
    }
}

extension FeedItem {
    /// Nil when the entry has no ID, no link and no title.
    fileprivate init?(entry: Element, base: URL, feedAuthor: String?) {
        let title = entry.first("title")?.plainText
        let link = entry.webPage(base: entry.base(in: base))
        let publishedAt = entry.first("published").flatMap { Date(atom: $0.text) }
        guard let id = entry.first("id")?.text.trimmed ?? madeID(link: link, title: title, publishedAt: publishedAt) else { return nil }

        self.init(
            id: id, title: title, link: link,
            // The source is the feed that the entry was copied from.
            author: entry.authorNames ?? entry.first("source")?.authorNames ?? feedAuthor,
            publishedAt: publishedAt, updatedAt: entry.first("updated").flatMap { Date(atom: $0.text) },
            summary: entry.first("summary")?.html, content: entry.first("content")?.html
        )
    }
}

/// An ID for an item whose feed gives none, the same each time the feed is read. The link alone isn't enough, because all the items of a
/// changelog can have the same one. The title counts only where there is no link or no date, because feeds correct their titles.
private func madeID(link: URL?, title: String?, publishedAt: Date?) -> String? {
    guard let start = link?.absoluteString ?? title else { return nil }
    let rest = publishedAt?.formatted(.iso8601) ?? (link == nil ? nil : title)
    return rest.map { "\(start) \($0)" } ?? start
}

extension Element {
    fileprivate var authorNames: String? {
        let names = all("author").compactMap { $0.first("name")?.text.onOneLine }
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }
}
