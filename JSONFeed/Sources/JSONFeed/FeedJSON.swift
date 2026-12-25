import Foundation

/// The JSON of a feed, with only what the reader uses. Each value is read on its own: one that is missing, blank, broken or of another
/// type is nil, and the rest of the feed is fine.
struct FeedJSON: DecodableWithConfiguration {
    let version: String?
    let title: String?
    let homePageURL: String?
    let author: String?
    let items: [Item]

    /// Throws when the JSON isn't an object, when one of its keys is broken, or when the feed has too many broken values.
    init(from decoder: any Decoder, configuration broken: BrokenValues) throws {
        let feed = try Object(decoder, broken)
        version = try feed.text(.version)
        title = try feed.textOrNumber(.title)
        homePageURL = try feed.text(.homePageURL)
        author = try feed.authorNames()
        items = try feed.list(.items)
    }

    struct Item: DecodableWithConfiguration {
        let id: String?
        let title: String?
        let url: String?
        let externalURL: String?
        let author: String?
        let datePublished: String?
        let dateModified: String?
        let summary: String?
        let contentHTML: String?
        let contentText: String?

        init(from decoder: any Decoder, configuration broken: BrokenValues) throws {
            let item = try Object(decoder, broken)
            id = try item.textOrNumber(.id)
            title = try item.textOrNumber(.title)
            url = try item.text(.url)
            externalURL = try item.text(.externalURL)
            author = try item.authorNames()
            datePublished = try item.text(.datePublished)
            dateModified = try item.text(.dateModified)
            summary = try item.text(.summary)
            contentHTML = try item.text(.contentHTML)
            contentText = try item.text(.contentText)
        }
    }
}

/// Counts the broken values of one feed. For each of them, Foundation goes through the data from the start to say where it is. A feed full
/// of them would take minutes, so there is a limit.
final class BrokenValues {
    private let limit = 1_000
    private var count = 0

    /// What `read` gives, or nil when the value is broken or of another type. Over the limit, it throws the error of the broken value.
    func orNil<Value>(_ read: () throws -> Value?) throws -> Value? {
        do {
            return try read()
        } catch DecodingError.typeMismatch, DecodingError.valueNotFound {
            return nil
        } catch {
            count += 1
            if count > limit { throw error }
            return nil
        }
    }
}

/// The keys of a feed, of an item and of an author.
private enum Key: String, CodingKey {
    case version, title, items, id, url, authors, author, name, summary
    case homePageURL = "home_page_url", externalURL = "external_url", datePublished = "date_published", dateModified = "date_modified"
    case contentHTML = "content_html", contentText = "content_text"
}

/// A feed, an item or an author in the JSON.
private struct Object {
    private let values: KeyedDecodingContainer<Key>
    private let broken: BrokenValues

    init(_ decoder: any Decoder, _ broken: BrokenValues) throws {
        values = try decoder.container(keyedBy: Key.self)
        self.broken = broken
    }

    func text(_ key: Key) throws -> String? {
        let text = try broken.orNil { try values.decodeIfPresent(String.self, forKey: key) }
        return text?.allSatisfy(\.isWhitespace) == false ? text : nil
    }

    /// Some feeds write an ID or a title such as `1984` as a number. `Decimal` keeps all the digits of a long one.
    func textOrNumber(_ key: Key) throws -> String? {
        try text(key) ?? broken.orNil { try values.decodeIfPresent(Decimal.self, forKey: key) }.map { "\($0)" }
    }

    /// The entries of the list that can be read.
    func list<Value>(_ key: Key) throws -> [Value] where Value: DecodableWithConfiguration, Value.DecodingConfiguration == BrokenValues {
        let entries = try broken.orNil { try values.decodeIfPresent([Entry<Value>].self, forKey: key, configuration: broken) }
        return entries?.compactMap(\.value) ?? []
    }

    /// The names in `authors`, or else the one in `author`, which is all that version 1 has.
    func authorNames() throws -> String? {
        let authors: [Author] = try list(.authors)
        let names = authors.compactMap(\.name)
        guard names.isEmpty else { return names.joined(separator: ", ") }
        return try broken.orNil { try values.decodeIfPresent(Author.self, forKey: .author, configuration: broken) }?.name
    }
}

private struct Author: DecodableWithConfiguration {
    let name: String?

    init(from decoder: any Decoder, configuration broken: BrokenValues) throws {
        name = try Object(decoder, broken).text(.name).flatMap { oneLine($0) }
    }
}

/// An entry of a list. One that can't be read is nil here, because as an error it would lose the whole list.
private struct Entry<Value: DecodableWithConfiguration>: DecodableWithConfiguration where Value.DecodingConfiguration == BrokenValues {
    let value: Value?

    init(from decoder: any Decoder, configuration broken: BrokenValues) throws {
        value = try broken.orNil { try Value(from: decoder, configuration: broken) }
    }
}
