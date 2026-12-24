import Foundation

extension Texts {
    /// What `read` makes of each text of the field, without those that it can't read.
    func all<Result>(_ field: Field, _ read: (String) -> Result?) -> [Result] {
        (self[field] ?? []).compactMap(read)
    }
}

extension FeedItem {
    /// Nil when the texts have no guid, no link and no title, because the item would have no ID.
    init?(_ texts: Texts, from url: URL, dates: DateReader) {
        let title = texts.all(.title, plainText).first
        let link = texts.all(.link) { webLink($0, from: url) }.first ?? texts.all(.permalink) { webLink($0) }.first
        let publishedAt = texts.all(.pubDate, dates.date).first ?? texts.all(.dcDate, dates.date).first
        let guid = texts.all(.permalink, oneLine).first ?? texts.all(.guid, oneLine).first
        guard let id = guid ?? madeID(link: link, title: title, publishedAt: publishedAt) else { return nil }

        let creators = texts.all(.creator, oneLine)
        let authors = creators.isEmpty ? texts.all(.author, authorName) : creators

        self.init(
            id: id, title: title, link: link, author: authors.isEmpty ? nil : authors.joined(separator: ", "),
            publishedAt: publishedAt, updatedAt: texts.all(.updated, dates.date).first,
            summary: texts.all(.description, html).first, content: texts.all(.encoded, html).first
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

/// The address of a web page, made absolute with the address of the feed. Without that, only an absolute one counts. Nil for any other
/// link, such as `javascript:` and `file:`, because the app opens these links.
func webLink(_ text: String, from url: URL? = nil) -> URL? {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, let link = URL(string: text, relativeTo: url)?.absoluteURL, link.host()?.isEmpty == false else { return nil }
    return ["http", "https"].contains(link.scheme?.lowercased()) ? link : nil
}

/// The name in "alice@example.com (Alice Smith)", the form that RSS has for `author`. Many feeds have only a name or only an address.
private func authorName(_ text: String) -> String? {
    guard let author = oneLine(text) else { return nil }
    guard author.hasSuffix(")"), let open = author.firstIndex(of: "("), author[..<open].contains("@") else { return author }
    return oneLine(author[open...].dropFirst().dropLast()) ?? oneLine(author[..<open])
}

/// The text as it is, or nil when it is blank.
private func html(_ text: String) -> String? {
    text.allSatisfy(\.isWhitespace) ? nil : text
}
