import Foundation
import JSONFeed
import Testing

@Suite struct LinkTests {
    @Test(arguments: [
        ("/a", "https://example.com/a"), ("b.html", "https://example.com/feeds/b.html"),
        ("https://other.example/x", "https://other.example/x"), (#"  https://example.com/c \n"#, "https://example.com/c"),
        ("HTTP://example.com/d", "HTTP://example.com/d"), ("javascript:alert(1)", nil), ("file:///etc/hosts", nil), ("mailto:a@b.com", nil),
        ("", nil), (" ", nil), ("ftp://example.com/e", nil), ("https:///f", nil),
    ] as [(String, String?)])
    func onlyWebLinksAreKept(inFeed: String, url: String?) throws {
        let feed = try read(json(#""home_page_url": "\#(inFeed)""#, items: #"{"id": "1", "url": "\#(inFeed)"}"#))
        let item = try #require(feed.items.first)
        #expect(feed.website?.absoluteString == url)
        #expect(item.link?.absoluteString == url)
        #expect(item.link?.baseURL == nil)
    }

    @Test(arguments: [
        (#""external_url": "https://other.example/x", "url": "/a""#, "https://example.com/a"),
        (#""external_url": "https://other.example/x""#, "https://other.example/x"),
        (#""external_url": "https://other.example/x", "url": "mailto:a@b.com""#, "https://other.example/x"),
        (#""image": "/a.png", "url": 5"#, nil),
    ] as [(String, String?)])
    func theLinkIsThePageOfTheItem(keys: String, url: String?) throws {
        #expect(try item(keys).link?.absoluteString == url)
    }
}
