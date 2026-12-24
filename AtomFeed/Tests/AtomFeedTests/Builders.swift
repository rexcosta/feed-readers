import AtomFeed
import Foundation
import Testing

/// Where the feeds of the tests come from.
let address = URL(string: "https://example.com/feeds/news.xml")!

func at(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

/// The data of an Atom feed with this in its root.
func atom(_ inside: String, attributes: String = "") -> Data {
    Data(#"<?xml version="1.0" encoding="utf-8"?><feed xmlns="http://www.w3.org/2005/Atom" \#(attributes)>\#(inside)</feed>"#.utf8)
}

/// What the reader makes of a feed with this in its root.
func feed(_ inside: String, attributes: String = "") throws -> Feed {
    try AtomReader().read(atom(inside, attributes: attributes), from: address)
}

/// What the reader makes of an entry with the ID "1" and this.
func item(_ inside: String) throws -> FeedItem {
    try #require(feed("<entry><id>1</id>\(inside)</entry>").items.first)
}

/// A title, a summary or a content, with a `type` or without one.
func element(_ name: String, type: String?, _ inside: String) -> String {
    "<\(name)\(type.map { " type=\"\($0)\"" } ?? "")>\(inside)</\(name)>"
}
