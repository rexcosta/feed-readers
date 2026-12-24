import Foundation
import JSONFeed
import Testing

@Suite struct TextTests {
    /// By the rules of `RSSFeed`: the standard says plain text, but some feeds have HTML in it.
    @Test(arguments: [
        (#""Tom &amp; Jerry""#, "Tom & Jerry"), (#""Don&#8217;t &hellip;""#, "Don’t …"), (#""<b>Bold</b> <a href='x'>move</a>""#, "Bold move"),
        (#""Array<Element> in Swift""#, "Array<Element> in Swift"), (#""AT&T, 1 < 2""#, "AT&T, 1 < 2"), (#""  Two\n  lines ""#, "Two lines"),
        ("1984", "1984"), ("true", nil),
    ] as [(String, String?)])
    func titlesArePlainText(inFeed: String, title: String?) throws {
        let feed = try read(json("\"title\": \(inFeed)", items: "{\"id\": \"1\", \"title\": \(inFeed)}"))
        #expect(feed == Feed(title: title, items: [FeedItem(id: "1", title: title)]))
    }
}
