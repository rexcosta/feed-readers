import Foundation

/// The JSON of a feed, with only what the reader uses. Each value is read on its own: one that is missing, blank, broken or of another
/// type is nil, and the rest of the feed is fine.
struct FeedJSON: Decodable {
    let version: String?
    let title: String?
    let homePageURL: String?
    let authors: [String]
    let items: [Item]

    /// Throws only when the JSON isn't an object.
    init(from decoder: any Decoder) throws {
        let feed = try decoder.container(keyedBy: Key.self)
        version = feed.text(.version)
        title = feed.textOrNumber(.title)
        homePageURL = feed.text(.homePageURL)
        authors = feed.authorNames
        items = feed.list(.items)
    }

    struct Item: Decodable {
        let id: String?
        let title: String?
        let url: String?
        let externalURL: String?
        let authors: [String]
        let datePublished: String?
        let dateModified: String?
        let summary: String?
        let contentHTML: String?
        let contentText: String?

        /// Throws only when the item isn't an object.
        init(from decoder: any Decoder) throws {
            let item = try decoder.container(keyedBy: Key.self)
            id = item.textOrNumber(.id)
            title = item.textOrNumber(.title)
            url = item.text(.url)
            externalURL = item.text(.externalURL)
            authors = item.authorNames
            datePublished = item.text(.datePublished)
            dateModified = item.text(.dateModified)
            summary = item.text(.summary)
            contentHTML = item.text(.contentHTML)
            contentText = item.text(.contentText)
        }
    }
}

/// The keys of a feed, of an item and of an author.
private enum Key: String, CodingKey {
    case version, title, items, id, url, authors, author, name, summary
    case homePageURL = "home_page_url", externalURL = "external_url", datePublished = "date_published", dateModified = "date_modified"
    case contentHTML = "content_html", contentText = "content_text"
}

private struct Author: Decodable {
    let name: String?

    init(from decoder: any Decoder) throws {
        name = try decoder.container(keyedBy: Key.self).text(.name).flatMap { oneLine($0) }
    }
}

/// An entry of a list. One that can't be read is nil here, because as an error it would lose the whole list.
private struct Entry<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: any Decoder) {
        value = try? Value(from: decoder)
    }
}

extension KeyedDecodingContainer<Key> {
    fileprivate func text(_ key: Key) -> String? {
        guard let text = try? decode(String.self, forKey: key), !text.allSatisfy(\.isWhitespace) else { return nil }
        return text
    }

    /// Some feeds write an ID or a title such as `1984` as a number. `Decimal` keeps all the digits of a long one.
    fileprivate func textOrNumber(_ key: Key) -> String? {
        text(key) ?? (try? decode(Decimal.self, forKey: key)).map { "\($0)" }
    }

    fileprivate func list<Value: Decodable>(_ key: Key) -> [Value] {
        ((try? decode([Entry<Value>].self, forKey: key)) ?? []).compactMap(\.value)
    }

    /// The names in `authors`, or else the one in `author`, which is all that version 1 has.
    fileprivate var authorNames: [String] {
        let authors: [Author] = list(.authors)
        let names = authors.compactMap(\.name)
        if names.isEmpty, let name = (try? decode(Author.self, forKey: .author))?.name { return [name] }
        return names
    }
}
