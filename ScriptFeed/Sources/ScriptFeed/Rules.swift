import Foundation

/// The items in what a script printed: a JSON object on each line.
func feed(printed output: Data, from url: URL) throws(ScriptError) -> Feed {
    // Only a line feed ends a line. `isNewline` would also split at U+2028, which `jq` leaves in a text as it is.
    let lines = output.split(separator: 0x0A)
        .map { String(decoding: $0, as: UTF8.self) }  // Half a character becomes "�": the decoder would refuse it.
        .filter { !$0.allSatisfy(\.isWhitespace) }

    let decoder = JSONDecoder()
    let dates = DateReader()
    var ids: Set<String> = []
    let items = lines.compactMap { try? decoder.decode(Line.self, from: Data($0.utf8)) }
        .compactMap { FeedItem($0, from: url, dates: dates) }
        .filter { ids.insert($0.id).inserted }

    guard lines.isEmpty || !items.isEmpty else { throw .wrongFormat }
    return Feed(website: webLink(url.absoluteString), items: items)
}

/// One line that a script printed. A number counts as text, because many websites number their items. Any other value that is no text
/// is nil, and the rest of the line still counts.
struct Line: Decodable {
    let id, title, link, author, publishedAt, updatedAt, summary, content: String?

    private enum Name: CodingKey {
        case id, title, link, author, publishedAt, updatedAt, summary, content
    }

    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: Name.self)
        func text(_ name: Name) -> String? {
            (try? values.decode(String.self, forKey: name)) ?? (try? values.decode(Decimal.self, forKey: name)).map { "\($0)" }
        }
        id = text(.id)
        title = text(.title)
        link = text(.link)
        author = text(.author)
        publishedAt = text(.publishedAt)
        updatedAt = text(.updatedAt)
        summary = text(.summary)
        content = text(.content)
    }
}

extension FeedItem {
    /// Nil when the line has no ID, no link and no title, because the item would have no ID.
    init?(_ line: Line, from url: URL, dates: DateReader) {
        let title = line.title.flatMap(plainText)
        // A link that was cut out of HTML has `&amp;` for each `&`.
        let link = line.link.flatMap(plainText).flatMap { webLink($0, from: url) }
        let publishedAt = line.publishedAt.flatMap(dates.date)
        guard let id = line.id.flatMap(oneLine) ?? madeID(link: link, title: title, publishedAt: publishedAt) else { return nil }

        self.init(
            id: id, title: title, link: link, author: line.author.flatMap(plainText), publishedAt: publishedAt,
            updatedAt: line.updatedAt.flatMap(dates.date), summary: line.summary.flatMap(html), content: line.content.flatMap(html)
        )
    }
}

/// An ID for an item whose script gives none, the same each time the script runs. The link alone isn't enough, because all the items of a
/// changelog can have the same one. The title counts only where there is no link or no date, because websites correct their titles.
private func madeID(link: URL?, title: String?, publishedAt: Date?) -> String? {
    guard let start = link?.absoluteString ?? title else { return nil }
    let rest = publishedAt?.formatted(.iso8601) ?? (link == nil ? nil : title)
    return rest.map { "\(start) \($0)" } ?? start
}

/// The address of a web page, made absolute with the address of the page that the script read. Without that, only an absolute one counts.
/// Nil for any other link, such as `javascript:` and `file:`, because the app opens these links.
private func webLink(_ text: String, from url: URL? = nil) -> URL? {
    let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !text.isEmpty, let link = URL(string: text, relativeTo: url)?.absoluteURL, link.host()?.isEmpty == false else { return nil }
    return ["http", "https"].contains(link.scheme?.lowercased()) ? link : nil
}

/// The text as it is, or nil when it is blank.
private func html(_ text: String) -> String? {
    text.allSatisfy(\.isWhitespace) ? nil : text
}
