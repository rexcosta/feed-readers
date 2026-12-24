import AtomFeed
import Foundation
import Testing

@Suite struct LinkTests {
    @Test(arguments: [
        ("/a", "https://example.com/a"), ("b.html", "https://example.com/feeds/b.html"),
        ("https://other.example/x", "https://other.example/x"), ("  https://example.com/c \n", "https://example.com/c"),
        ("HTTP://example.com/d", "HTTP://example.com/d"), ("javascript:alert(1)", nil), ("file:///etc/hosts", nil), ("mailto:a@b.com", nil),
        ("", nil), (" ", nil), ("ftp://example.com/e", nil), ("https:///f", nil),
    ] as [(String, String?)])
    func onlyWebLinksAreKept(href: String, url: String?) throws {
        let link = #"<link href="\#(href)"/>"#
        let feed = try feed("\(link)<entry><id>1</id>\(link)</entry>")
        let item = try #require(feed.items.first)
        #expect(feed.website?.absoluteString == url)
        #expect(item.link?.absoluteString == url)
        #expect(item.link?.baseURL == nil)
    }

    @Test(arguments: [
        (#"<link href="/a"/>"#, "https://example.com/a"),
        (#"<link rel="alternate" href="/a"/>"#, "https://example.com/a"),
        (#"<link rel="self" href="/self"/><link rel="edit" href="/edit"/><link rel="enclosure" href="/a.mp3"/>"#, nil),
        (#"<link rel="replies" href="/replies"/><link rel="related" href="/related"/><link href="/a"/>"#, "https://example.com/a"),
        (#"<link href="/a"/><link rel="alternate" href="/b"/>"#, "https://example.com/a"),
        (#"<link type="application/pdf" href="/a.pdf"/><link type="text/html" href="/a"/><link href="/b"/>"#, "https://example.com/a"),
        (#"<link type="application/pdf" href="/a.pdf"/><link href="/b"/><link type="text/html" href="/a"/>"#, "https://example.com/b"),
        (#"<link type="application/pdf" href="/a.pdf"/><link type="audio/mpeg" href="/a.mp3"/>"#, "https://example.com/a.pdf"),
        (#"<link href="mailto:a@b.com"/><link/><link href="/a"/>"#, "https://example.com/a"),
    ] as [(String, String?)])
    func theLinkIsTheAlternateOne(links: String, url: String?) throws {
        #expect(try item(links).link?.absoluteString == url)
        #expect(try feed(links).website?.absoluteString == url)
    }

    @Test func relativeLinksUseTheBase() throws {
        let feed = try feed("""
            <link href="./"/>
            <entry xml:base="2026/"><id>1</id><link href="a.html"/></entry>
            <entry><id>2</id><link href="b.html"/></entry>
            <entry><id>3</id><link xml:base="/about/" href="c.html"/></entry>
            <entry><id>4</id><link href="https://other.example/d.html"/></entry>
            """, attributes: #"xml:base="https://example.org/blog/""#)
        #expect(feed.website?.absoluteString == "https://example.org/blog/")
        #expect(feed.items.map(\.link?.absoluteString) == [
            "https://example.org/blog/2026/a.html", "https://example.org/blog/b.html", "https://example.org/about/c.html",
            "https://other.example/d.html",
        ])
    }
}
