import AtomFeed
import Foundation
import Testing

@Suite struct EntryTests {
    @Test func theFeedGivesTitleAndWebsite() throws {
        let feed = try feed("""
            <entry><id>1</id><title>One</title><link href="https://example.com/1"/></entry>
            <link rel="self" href="https://example.com/feeds/news.xml"/>
            <link rel="alternate" href="https://example.com/"/>
            <title>News</title>
            <entry><id>2</id><title>Two</title><link rel="alternate" href="https://example.com/2"/></entry>
            """)
        #expect(feed.title == "News")
        #expect(feed.website == URL(string: "https://example.com/"))
        #expect(feed.items.map(\.title) == ["One", "Two"])
    }

    @Test func anEntryHasAllItsFields() throws {
        let feed = try feed("""
            <entry>
                <id>tag:example.com,2026:post-1</id>
                <title>First post</title>
                <link href="https://example.com/1"/>
                <author><name>Alice</name><uri>https://example.com/alice</uri><email>alice@example.com</email></author>
                <published>2026-12-18T10:00:00Z</published>
                <updated>2026-12-19T11:30:00Z</updated>
                <summary type="html">&lt;p&gt;Short&lt;/p&gt;</summary>
                <content type="html">&lt;p&gt;Long&lt;/p&gt;</content>
            </entry>
            """)
        let item = FeedItem(
            id: "tag:example.com,2026:post-1", title: "First post", link: URL(string: "https://example.com/1"), author: "Alice",
            publishedAt: at("2026-12-18T10:00:00Z"), updatedAt: at("2026-12-19T11:30:00Z"), summary: "<p>Short</p>", content: "<p>Long</p>"
        )
        #expect(feed == Feed(items: [item]))
    }

    @Test func aFeedWithoutEntriesHasNoItems() throws {
        #expect(try feed("<title>News</title>") == Feed(title: "News"))
        #expect(try feed("") == Feed())
    }

    @Test func itemsKeepTheirOrder() throws {
        let feed = try feed("""
            <entry><id>b</id><updated>2026-12-17T10:00:00Z</updated></entry>
            <entry><id>c</id><updated>2026-12-19T10:00:00Z</updated></entry>
            <entry><id>a</id><updated>2026-12-18T10:00:00Z</updated></entry>
            """)
        #expect(feed.items.map(\.id) == ["b", "c", "a"])
    }

    @Test func anItemWithoutAnIDGetsOneFromTheRest() throws {
        let date = "<published>2026-12-18T10:00:00Z</published>"
        let feed = try feed("""
            <entry><id>
                post-1
            </id><title>One</title><link href="/1"/>\(date)</entry>
            <entry><title>Two</title><link href="/2"/>\(date)</entry>
            <entry><id> </id><title>Three</title><link href="/3"/></entry>
            <entry><link href="/4"/></entry>
            <entry><title>Five</title>\(date)</entry>
            <entry><title>Six</title></entry>
            <entry><summary>No ID, link or title</summary>\(date)</entry>
            <entry><id>post-8</id></entry>
            """)
        #expect(feed.items.map(\.id) == [
            "post-1", "https://example.com/2 2026-12-18T10:00:00Z", "https://example.com/3 Three", "https://example.com/4",
            "Five 2026-12-18T10:00:00Z", "Six", "post-8",
        ])
    }

    /// As in a changelog that is one page.
    @Test func itemsThatShareALinkAllShow() throws {
        let feed = try feed("""
            <entry><link href="/changes"/><title>New</title><published>2026-12-18T10:00:00Z</published></entry>
            <entry><link href="/changes"/><title>New</title><published>2026-12-17T10:00:00Z</published></entry>
            <entry><link href="/changes"/><title>Version 2</title></entry>
            <entry><link href="/changes"/><title>Version 1</title></entry>
            """)
        #expect(feed.items.count == 4)
    }

    @Test func itemsWithTheSameIDShowOnce() throws {
        let feed = try feed("""
            <entry><id>https://example.com/1</id><title>First</title></entry>
            <entry><id>2</id><title>Other</title></entry>
            <entry><id>https://example.com/1</id><title>Second</title></entry>
            """)
        #expect(feed.items.map(\.title) == ["First", "Other"])
    }

    @Test func elementsOfOtherNamespacesDoNotCount() throws {
        let media = """
            <media:title>Photo</media:title><media:description>A photo</media:description><media:content url="a.jpg">Pixels</media:content>
            """
        let own = "<title>Own</title><content>Long</content>"
        let feed = try feed(
            "<entry><id>1</id>\(own)\(media)</entry><entry><id>2</id>\(media)\(own)</entry><entry><id>3</id>\(media)</entry>",
            attributes: #"xmlns:media="http://search.yahoo.com/mrss/""#
        )
        #expect(feed.items == [
            FeedItem(id: "1", title: "Own", content: "Long"), FeedItem(id: "2", title: "Own", content: "Long"), FeedItem(id: "3"),
        ])
    }

    /// The content of the entry is another feed, and a title is in places where Atom has none.
    @Test func elementsInAnUnexpectedPlaceDoNotCount() throws {
        let feed = try feed("""
            <group><entry><id>0</id></entry></group>
            <entry>
                <group><title>Not here</title></group>
                <content type="application/atom+xml"><feed><title>Inner</title><entry><id>2</id></entry></feed></content>
                <author><id>3</id><title>Not here</title><name>Alice</name></author>
                <id>1</id>
            </entry>
            """)
        #expect(feed == Feed(items: [FeedItem(id: "1", author: "Alice")]))
    }

    // MARK: Authors

    @Test func severalAuthorsAreJoined() throws {
        #expect(try item("<author><name>Alice</name></author><author><name>Bob</name></author>").author == "Alice, Bob")
    }

    @Test func authors() throws {
        let feed = try feed("""
            <entry><id>1</id><author><email>bob@example.com</email><name> Bob
                Smith </name></author><contributor><name>Carol</name></contributor></entry>
            <entry><id>2</id></entry>
            <entry><id>3</id><author><email>bob@example.com</email><uri>https://example.com/bob</uri></author></entry>
            <author><name>Alice</name><email>alice@example.com</email></author>
            <author><name>Dave</name></author>
            """)
        #expect(feed.items.map(\.author) == ["Bob Smith", "Alice, Dave", "Alice, Dave"])
        #expect(try item("<author><email>bob@example.com</email></author>").author == nil)
    }

    @Test func theSourceOfAnEntryIsNotTheEntry() throws {
        let source = """
            <source>
                <id>source</id><title>Source</title><updated>2020-01-01T00:00:00Z</updated>
                <link href="https://source.example/"/><author><name>Sam</name></author>
            </source>
            """
        let own = """
            <id>1</id><title>Own</title><updated>2026-12-18T10:00:00Z</updated>
            <link href="https://example.com/1"/><author><name>Alice</name></author>
            """
        let item = FeedItem(
            id: "1", title: "Own", link: URL(string: "https://example.com/1"), author: "Alice", updatedAt: at("2026-12-18T10:00:00Z")
        )
        #expect(try feed("<entry>\(source)\(own)</entry>").items == [item])
        #expect(try feed("<entry>\(own)\(source)</entry>").items == [item])

        let withoutAuthor = try feed("<author><name>Alice</name></author><entry><id>1</id>\(source)</entry>")
        #expect(withoutAuthor.items == [FeedItem(id: "1", author: "Sam")])
    }
}
