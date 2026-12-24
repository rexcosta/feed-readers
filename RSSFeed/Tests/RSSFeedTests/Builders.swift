import Foundation
import Testing
import RSSFeed

let address = URL(string: "https://example.com/feeds/news.xml")!

func at(_ text: String) -> Date { try! Date(text, strategy: .iso8601) }

/// The XML of a feed with this in its channel.
func rss(_ channel: String) -> String {
    """
    <?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom" xmlns:content="http://purl.org/rss/1.0/modules/content/"
        xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:media="http://search.yahoo.com/mrss/">
    <channel>\(channel)</channel>
    </rss>
    """
}

func read(_ xml: String) throws -> Feed {
    try RSSReader().read(Data(xml.utf8), from: address)
}

/// The item that the reader makes of `<item>` with this in it.
func item(_ xml: String) throws -> FeedItem {
    try #require(try read(rss("<item>\(xml)</item>")).items.first)
}
