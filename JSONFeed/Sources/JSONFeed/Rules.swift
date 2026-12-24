import Foundation

extension FeedItem {
    /// Nil when the item has no ID, no link and no title. `url` is the address of the feed.
    init?(_ item: FeedJSON.Item, from url: URL, feedAuthors: [String]) {
        let title = item.title.flatMap(plainText)
        // `url` is the page of the item itself. In a link blog, `external_url` is the article that it writes about.
        let link = item.url.flatMap { webLink($0, from: url) } ?? item.externalURL.flatMap { webLink($0, from: url) }
        let publishedAt = item.datePublished.flatMap { Date(rfc3339: $0) }
        guard let id = item.id.flatMap({ oneLine($0) }) ?? madeID(link: link, title: title, publishedAt: publishedAt) else { return nil }

        let authors = item.authors.isEmpty ? feedAuthors : item.authors

        self.init(
            id: id, title: title, link: link, author: authors.isEmpty ? nil : authors.joined(separator: ", "),
            publishedAt: publishedAt, updatedAt: item.dateModified.flatMap { Date(rfc3339: $0) },
            summary: item.summary.map(html(ofSummary:)), content: item.contentHTML ?? item.contentText.map(html(ofText:))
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

/// The address of a web page, made absolute with the address of the feed. Nil for any other link, such as `javascript:` and `file:`,
/// because the app opens these links.
func webLink(_ text: String, from url: URL) -> URL? {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, let link = URL(string: text, relativeTo: url)?.absoluteURL, link.host()?.isEmpty == false else { return nil }
    return ["http", "https"].contains(link.scheme?.lowercased()) ? link : nil
}
