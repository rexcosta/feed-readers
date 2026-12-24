import Foundation
import Testing
import RSSFeed

@Suite struct ItemTests {
    @Test func anItemHasAllItsFields() throws {
        let item = try item("""
            <guid isPermaLink="false">post-1</guid>
            <title>One</title>
            <link>https://example.com/1</link>
            <dc:creator>Alice Smith</dc:creator>
            <pubDate>Fri, 18 Dec 2026 10:00:00 GMT</pubDate>
            <atom:updated>2026-12-18T11:00:00Z</atom:updated>
            <description><![CDATA[<p>Short</p>]]></description>
            <content:encoded><![CDATA[<p>Long</p>]]></content:encoded>
            """)
        #expect(item == FeedItem(
            id: "post-1", title: "One", link: URL(string: "https://example.com/1"), author: "Alice Smith",
            publishedAt: at("2026-12-18T10:00:00Z"), updatedAt: at("2026-12-18T11:00:00Z"), summary: "<p>Short</p>", content: "<p>Long</p>"
        ))
    }

    // MARK: Links

    @Test(arguments: [
        ("/a", "https://example.com/a"), ("b.html", "https://example.com/feeds/b.html"), ("https://other.example/x", "https://other.example/x"),
        ("\n  https://other.example/x ", "https://other.example/x"), ("javascript:alert(1)", nil), ("file:///etc/hosts", nil),
        ("mailto:a@b.com", nil), ("ftp://example.com/a", nil), ("https:a", nil), ("", nil), (" ", nil),
    ] as [(String, String?)])
    func onlyWebLinksAreKept(link: String, expected: String?) throws {
        let feed = try read(rss("<link>\(link)</link><item><title>One</title><link>\(link)</link></item>"))
        for url in [feed.website, try #require(feed.items.first).link] {
            #expect(url?.absoluteString == expected)
            #expect(url?.baseURL == nil)
        }
    }

    @Test(arguments: [
        (#"<guid isPermaLink="true">https://example.com/1</guid>"#, "https://example.com/1"),
        ("<guid>https://example.com/1</guid>", "https://example.com/1"),
        (#"<guid isPermaLink="false">https://example.com/1</guid>"#, nil),
        ("<guid>post-1</guid>", nil),
        (#"<guid isPermaLink="true">post-1</guid>"#, nil),
        ("<guid>https://example.com/1</guid><link>https://example.com/one</link>", "https://example.com/one"),
    ] as [(String, String?)])
    func theGUIDIsTheLinkWhenItMayBe(xml: String, link: String?) throws {
        #expect(try item(xml).link?.absoluteString == link)
    }

    // MARK: Text

    @Test(arguments: ["", " ", "\n\t "])
    func blankTextIsNil(blank: String) throws {
        let feed = try read(rss("""
            <title>\(blank)</title>
            <item><guid>post-1</guid><title>\(blank)</title><dc:creator>\(blank)</dc:creator><author>\(blank)</author>
            <description>\(blank)</description><content:encoded>\(blank)</content:encoded></item>
            """))
        #expect(feed == Feed(items: [FeedItem(id: "post-1")]))
    }

    @Test(arguments: [
        ("<dc:creator>Alice</dc:creator><author>bob@example.com</author>", "Alice"),
        ("<author>bob@example.com</author><dc:creator>Alice</dc:creator>", "Alice"),
        ("<author>alice@example.com (Alice Smith)</author>", "Alice Smith"),
        ("<author>alice@example.com</author>", "alice@example.com"),
        ("<author>Alice (Editor)</author>", "Alice (Editor)"),
        ("<author>alice@example.com ()</author>", "alice@example.com"),
        ("<dc:creator> </dc:creator><author>alice@example.com (Alice\n Smith)</author>", "Alice Smith"),
    ])
    func authors(xml: String, author: String) throws {
        #expect(try item("<guid>post-1</guid>" + xml).author == author)
    }

    @Test(arguments: [
        "<dc:creator>Alice</dc:creator><dc:creator>Bob</dc:creator>",
        "<author>alice@example.com (Alice)</author><author>bob@example.com (Bob)</author>",
    ])
    func severalAuthorsAreJoined(xml: String) throws {
        #expect(try item("<guid>post-1</guid>" + xml).author == "Alice, Bob")
    }

    @Test func summaryAndContentAreHTML() throws {
        let html = "&lt;p&gt;Tom &amp;amp; co&lt;/p&gt;"
        let escaped = try item("<guid>post-1</guid><description>\(html)</description><content:encoded>\(html)</content:encoded>")
        #expect(escaped == FeedItem(id: "post-1", summary: "<p>Tom &amp; co</p>", content: "<p>Tom &amp; co</p>"))

        let notEscaped = try item("<guid>post-1</guid><description>Some <b>bold</b> text</description>")
        #expect(notEscaped.summary == "Some bold text")
    }

    // MARK: Elements that do not count

    @Test(arguments: [
        "<image><title>The logo</title><link>/logo</link></image>",
        "<item><title>Another item</title><guid>post-2</guid></item>",
        "<media:group><title>A picture</title></media:group>",
    ])
    func elementsInOtherElementsDoNotCount(other: String) throws {
        let own = "<guid>post-1</guid><title>One</title>"
        for xml in [other + own, own + other] {
            #expect(try read(rss("<item>\(xml)</item>")).items == [FeedItem(id: "post-1", title: "One")])
        }
    }

    /// `XMLParser` takes such a prefix away without an error.
    @Test func elementsWithAnUndeclaredPrefixDoNotCount() throws {
        let feed = try read("""
            <rss version="2.0"><channel><media:title>A picture</media:title><title>News</title>
            <item><guid>post-1</guid><media:title>A picture</media:title></item></channel></rss>
            """)
        #expect(feed == Feed(title: "News", items: [FeedItem(id: "post-1")]))
    }

    @Test func elementsOfOtherNamespacesDoNotCount() throws {
        let own = "<title>One</title><description>Short</description>"
        let media = "<media:title>A picture</media:title><media:description>Its caption</media:description>"
        let expected = FeedItem(id: "post-1", title: "One", summary: "Short")
        #expect(try item("<guid>post-1</guid>" + own + media) == expected)
        #expect(try item("<guid>post-1</guid>" + media + own) == expected)
        #expect(try item("<guid>post-1</guid>" + media) == FeedItem(id: "post-1"))
    }
}
