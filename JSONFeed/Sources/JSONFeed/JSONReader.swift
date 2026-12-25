import Foundation

/// Reads JSON Feeds.
public struct JSONReader: Sendable {
    public init() {}

    /// Whether the data is a JSON Feed. Looks at its `version` only.
    public func canRead(_ data: Data) -> Bool {
        do { _ = try json(in: data) } catch { return error != .wrongFormat }
        return true
    }

    /// The feed in the data. `url` is where the data came from: it makes relative links absolute.
    public func read(_ data: Data, from url: URL) throws(FeedError) -> Feed {
        let json = try json(in: data)
        var ids: Set<String> = []
        let items = json.items
            .compactMap { FeedItem($0, from: url, feedAuthor: json.author) }
            .filter { ids.insert($0.id).inserted }
        return Feed(title: json.title.flatMap(plainText), website: json.homePageURL.flatMap { webLink($0, from: url) }, items: items)
    }
}

/// Blank space, and the bytes of a byte order mark.
private let blank = Set(" \t\r\n\u{FEFF}".utf8)

/// The JSON of the feed in the data. Both methods of the reader use it, so that they agree on what a JSON Feed is.
private func json(in data: Data) throws(FeedError) -> FeedJSON {
    // `JSONDecoder` reads a byte order mark only at the very start, and not after blank space.
    let text = data.drop { blank.contains($0) }
    do {
        let json = try JSONDecoder().decode(FeedJSON.self, from: text, configuration: BrokenValues())
        if json.version?.contains("jsonfeed.org/version/") == true { return json }
    } catch {
        if isMeantAsJSONFeed(text) {
            let fine = text.prefix(position(of: error) ?? text.count)
            throw .brokenJSON(line: 1 + data[..<fine.endIndex].count { $0 == UInt8(ascii: "\n") })
        }
    }
    throw .wrongFormat
}

/// Whether broken JSON was meant as a JSON Feed. Then an app should hear that it is broken, and not that it is no feed.
private func isMeantAsJSONFeed(_ text: Data) -> Bool {
    let addresses = ["jsonfeed.org/version/", #"jsonfeed.org\/version\/"#]
    return text.first == UInt8(ascii: "{") && addresses.contains { text.firstRange(of: Data($0.utf8)) != nil }
}

/// How many bytes there are before the error. Nil when the data ends too early: Foundation gives no position then. No header of Foundation
/// names this key, so `brokenJSONSaysTheLine` is there to notice when it changes.
private func position(of error: any Error) -> Int? {
    guard case DecodingError.dataCorrupted(let context) = error else { return nil }
    return (context.underlyingError as NSError?)?.userInfo["NSJSONSerializationErrorIndex"] as? Int
}
