import Foundation
import JSONFeed
import Testing

/// Where the feeds of the tests come from.
let address = URL(string: "https://example.com/feeds/news.json")!

func at(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

/// The JSON of a feed with these keys, such as `"title": "News"`, and these items.
func json(_ keys: String = "", items: String = "") -> String {
    #"{"version": "https://jsonfeed.org/version/1.1", \#(keys.isEmpty ? "" : "\(keys), ")"items": [\#(items)]}"#
}

func read(_ text: String) throws -> Feed { try JSONReader().read(Data(text.utf8), from: address) }

/// What the reader makes of an item with the ID "1" and these keys.
func item(_ keys: String) throws -> FeedItem {
    try #require(read(json(items: #"{"id": "1", \#(keys)}"#)).items.first)
}
