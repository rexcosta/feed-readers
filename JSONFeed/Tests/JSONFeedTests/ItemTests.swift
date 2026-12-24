import Foundation
import JSONFeed
import Testing

@Suite struct ItemTests {
    @Test func theFeedGivesTitleAndWebsite() throws {
        let keys = """
            "title": "News", "description": "About",
            "home_page_url": "https://example.com/", "feed_url": "https://example.com/feeds/news.json"
            """
        let feed = try read(json(keys, items: #"{"id": "1", "title": "One", "url": "https://example.com/1"}"#))
        #expect(feed.title == "News")
        #expect(feed.website == URL(string: "https://example.com/"))
        #expect(feed.items.map(\.title) == ["One"])
    }

    @Test func anItemHasAllItsFields() throws {
        let feed = try read(json(items: """
            {
                "id": "post-1", "url": "https://example.com/1", "external_url": "https://other.example/x", "title": "First post",
                "authors": [{"name": "Alice", "url": "https://example.com/alice", "avatar": "https://example.com/alice.png"}],
                "date_published": "2026-12-18T10:00:00Z", "date_modified": "2026-12-19T11:30:00Z",
                "summary": "Short", "content_html": "<p>Long</p>", "content_text": "Long", "image": "https://example.com/1.png",
                "tags": ["a"], "attachments": [{"url": "https://example.com/1.mp3", "mime_type": "audio/mpeg"}], "_custom": {"id": 7}
            }
            """))
        let item = FeedItem(
            id: "post-1", title: "First post", link: URL(string: "https://example.com/1"), author: "Alice",
            publishedAt: at("2026-12-18T10:00:00Z"), updatedAt: at("2026-12-19T11:30:00Z"), summary: "Short", content: "<p>Long</p>"
        )
        #expect(feed == Feed(items: [item]))
    }

    @Test(arguments: ["", #", "items": null"#, #", "items": {"0": {"id": "1"}}"#])
    func aFeedWithoutAListOfItemsHasNone(items: String) throws {
        #expect(try read(#"{"version": "https://jsonfeed.org/version/1.1", "title": "News"\#(items)}"#) == Feed(title: "News"))
    }

    @Test func itemsKeepTheirOrder() throws {
        let feed = try read(json(items: """
            {"id": "b", "date_published": "2026-12-17T10:00:00Z"}, {"id": "c", "date_published": "2026-12-19T10:00:00Z"},
            {"id": "a", "date_published": "2026-12-18T10:00:00Z"}
            """))
        #expect(feed.items.map(\.id) == ["b", "c", "a"])
    }

    // MARK: IDs

    @Test(arguments: [
        (#"" post-1\n""#, "post-1"), ("7", "7"), ("12345678901234567890", "12345678901234567890"), ("1.5", "1.5"),
    ])
    func anIDIsText(inFeed: String, id: String) throws {
        #expect(try read(json(items: "{\"id\": \(inFeed)}")).items == [FeedItem(id: id)])
    }

    @Test func anItemWithoutAnIDGetsOneFromTheRest() throws {
        let date = #""date_published": "2026-12-18T10:00:00Z""#
        let feed = try read(json(items: """
            {"id": "post-1", "title": "One", "url": "/1", \(date)},
            {"title": "Two", "url": "/2", \(date)},
            {"id": " ", "title": "Three", "url": "/3"},
            {"id": true, "url": "/4"},
            {"id": null, "title": "Five", \(date)},
            {"title": "Six"},
            {"summary": "No ID, link or title", \(date)},
            {"id": "post-8"}
            """))
        #expect(feed.items.map(\.id) == [
            "post-1", "https://example.com/2 2026-12-18T10:00:00Z", "https://example.com/3 Three", "https://example.com/4",
            "Five 2026-12-18T10:00:00Z", "Six", "post-8",
        ])
    }

    /// As in a changelog that is one page.
    @Test func itemsThatShareALinkAllShow() throws {
        let feed = try read(json(items: """
            {"url": "/changes", "title": "New", "date_published": "2026-12-18T10:00:00Z"},
            {"url": "/changes", "title": "New", "date_published": "2026-12-17T10:00:00Z"},
            {"url": "/changes", "title": "Version 2"},
            {"url": "/changes", "title": "Version 1"}
            """))
        #expect(feed.items.count == 4)
    }

    @Test func itemsWithTheSameIDShowOnce() throws {
        let feed = try read(json(items: """
            {"id": "1", "title": "First"}, {"id": "2", "title": "Other"}, {"id": 1, "title": "Second"}
            """))
        #expect(feed.items.map(\.title) == ["First", "Other"])
    }

    // MARK: What is broken

    @Test func anOddItemLosesOnlyItself() throws {
        #expect(try read(json(items: #"null, "x", 5, [], {"id": "1"}"#)).items == [FeedItem(id: "1")])
    }

    /// Foundation doesn't promise this. Where a macOS refuses the whole feed, `read` throws `brokenJSON`.
    @Test(arguments: [
        Array("Two\nlines".utf8), Array("Two\tcolumns".utf8), Array(#"Half an emoji \uD83D"#.utf8), Array(#"C:\dir"#.utf8),
        Array("caf".utf8) + [0xE9],
    ])
    func aBrokenTextLosesOnlyItself(broken: [UInt8]) throws {
        let parts = json(items: #"{"id": "1", "title": "One"}, {"id": "2", "title": "BROKEN", "url": "/2"}, {"id": "3", "title": "Three"}"#)
            .split(separator: "BROKEN").map { Data($0.utf8) }
        let feed = try JSONReader().read(parts[0] + broken + parts[1], from: address)
        #expect(feed.items == [
            FeedItem(id: "1", title: "One"), FeedItem(id: "2", link: URL(string: "https://example.com/2")),
            FeedItem(id: "3", title: "Three"),
        ])
    }

    /// To say where a broken value is, Foundation goes through the data from the start. With no limit, a feed full of them takes minutes.
    @Test(arguments: [
        "\"title\": \"Two\tcolumns\"", "\"id\": 01", "\"Two\tcolumns\": 1", "\"authors\": [{\"name\": \"Two\tcolumns\"}]",
        "\"author\": {\"name\": \"Two\tcolumns\"}",
    ])
    func moreThanAThousandBrokenValuesRefuseTheFeed(keys: String) throws {
        let thousand = Array(repeating: "{\(keys)}", count: 1_000).joined(separator: ",\n")
        #expect(try read(json(items: thousand + #", {"id": "fine"}"#)).items == [FeedItem(id: "fine")])
        #expect(throws: FeedError.brokenJSON(line: 1_001)) { try read(json(items: thousand + ",\n{\(keys)}")) }
    }

    /// An archive can have thousands of items with a number as their ID.
    @Test func valuesOfAnotherTypeAreNotBroken() throws {
        let items = (1...1_001).map { #"{"id": \#($0), "title": null, "url": 5, "authors": "Bob"}, null"# }
        #expect(try read(json(items: items.joined(separator: ","))).items.count == 1_001)
    }

    // MARK: Authors

    @Test(arguments: [
        (#""authors": [{"name": "Alice"}, {"name": " Bob\n Smith "}]"#, "Alice, Bob Smith"), (#""author": {"name": "Alice"}"#, "Alice"),
        (#""author": {"name": "Old"}, "authors": [{"name": "Alice"}]"#, "Alice"), (#""author": {"name": "Alice"}, "authors": []"#, "Alice"),
        (#""authors": [{"url": "https://example.com/bob"}, {"name": "Alice"}]"#, "Alice"),
        (#""title": "No author""#, "Feed"), (#""authors": [{"url": "https://example.com/bob"}]"#, "Feed"), (#""authors": "Bob""#, "Feed"),
    ])
    func authors(keys: String, author: String) throws {
        for ofFeed in [#""authors": [{"name": "Feed"}]"#, #""author": {"name": "Feed"}"#] {
            #expect(try read(json(ofFeed, items: #"{"id": "1", \#(keys)}"#)).items.first?.author == author)
        }
    }

    /// With a copy for each item, a long name in a small feed would take gigabytes.
    @Test func theAuthorOfTheFeedIsInMemoryOnce() throws {
        let authors = #""authors": [{"name": "Alice of the news desk"}, {"name": "Bob"}]"#
        let feed = try read(json(authors, items: #"{"id": "1"}, {"id": "2"}"#))
        #expect(feed.items.map(\.author) == ["Alice of the news desk, Bob", "Alice of the news desk, Bob"])
        let places = feed.items.map { $0.author?.utf8.withContiguousStorageIfAvailable { $0.baseAddress } }
        #expect(places[0] != nil && places[0] == places[1])
    }
}
