import Foundation
import Testing
import RSSFeed

@Suite struct ChannelTests {
    private static let ofItsOwn = "<title>News</title><link>https://example.com</link>"
    private static let ofOthers = """
        <atom:link rel="self" href="https://example.com/feeds/news.xml"/>
        <image><url>https://example.com/logo.png</url><title>The logo</title><link>https://example.com/logo</link></image>
        <textInput><title>Search</title><description>Find it</description><name>q</name><link>https://example.com/search</link></textInput>
        """

    @Test(arguments: [ofOthers + ofItsOwn, ofItsOwn + ofOthers])
    func theChannelGivesTitleAndWebsite(channel: String) throws {
        #expect(try read(rss(channel)) == Feed(title: "News", website: URL(string: "https://example.com")))
    }

    @Test(arguments: [#"<rss version="2.0"/>"#, "<rss><title>News</title><item><title>One</title></item></rss>"])
    func aFeedWithoutAChannelIsEmpty(xml: String) throws {
        #expect(try read(xml) == Feed())
    }

    @Test func itemsKeepTheirOrder() throws {
        let items = ["One", "Two", "Three"].map { "<item><title>\($0)</title></item>" }
        #expect(try read(rss(items.joined())).items.map(\.title) == ["One", "Two", "Three"])
    }

    @Test func anItemWithoutAnIDGetsOneFromTheRest() throws {
        let date = "<pubDate>Fri, 18 Dec 2026 10:00:00 GMT</pubDate>"
        let feed = try read(rss("""
            <item><guid>post-1</guid><link>/1</link><title>One</title>\(date)</item>
            <item><link>/2</link><title>Two</title>\(date)</item>
            <item><link>/3</link><title>Three</title></item>
            <item><link>/4</link></item>
            <item><title>Five</title>\(date)</item>
            <item><title>Six</title></item>
            <item><description>No ID, link or title</description>\(date)</item>
            <item><guid>post-8</guid></item>
            """))
        #expect(feed.items.map(\.id) == [
            "post-1", "https://example.com/2 2026-12-18T10:00:00Z", "https://example.com/3 Three", "https://example.com/4",
            "Five 2026-12-18T10:00:00Z", "Six", "post-8",
        ])
    }

    /// As in a changelog that is one page.
    @Test func itemsThatShareALinkAllShow() throws {
        let feed = try read(rss("""
            <item><link>/changes</link><title>New</title><pubDate>Fri, 18 Dec 2026 10:00:00 GMT</pubDate></item>
            <item><link>/changes</link><title>New</title><pubDate>Thu, 17 Dec 2026 10:00:00 GMT</pubDate></item>
            <item><link>/changes</link><title>Version 2</title></item>
            <item><link>/changes</link><title>Version 1</title></item>
            """))
        #expect(feed.items.count == 4)
    }

    @Test func itemsWithTheSameIDShowOnce() throws {
        let feed = try read(rss("""
            <item><guid>post-1</guid><title>One</title></item>
            <item><guid>post-2</guid><title>Two</title></item>
            <item><guid>post-1</guid><title>One again</title></item>
            """))
        #expect(feed.items.map(\.title) == ["One", "Two"])
    }
}
