import Foundation
import Testing
import ScriptFeed

@Suite struct ItemTests {
    /// What the reader makes of a script that prints these lines.
    private func read(_ lines: String, from url: URL = address) async throws -> Feed {
        try await Script("cat lines", files: ["lines": Data(lines.utf8)]).read(from: url)
    }

    /// The item of a line with these names in it.
    private func item(_ names: String) async throws -> FeedItem {
        try #require(await read("{\(names)}").items.first)
    }

    @Test func anItemHasAllItsNames() async throws {
        let item = try await item(
            #""id":"post-1","title":"One","link":"https://example.com/1","author":"Alice Smith","publishedAt":"2026-12-18T10:00:00Z","#
                + #""updatedAt":"2026-12-18T11:00:00Z","summary":"<p>Short</p>","content":"<p>Tom &amp; co</p>","tags":{"a":[1]}"#
        )
        #expect(item == FeedItem(
            id: "post-1", title: "One", link: URL(string: "https://example.com/1"), author: "Alice Smith",
            publishedAt: at("2026-12-18T10:00:00Z"), updatedAt: at("2026-12-18T11:00:00Z"),
            summary: "<p>Short</p>", content: "<p>Tom &amp; co</p>"
        ))
    }

    @Test(arguments: ["null", #""""#, #"" \n ""#, "true", #"["a"]"#, #"{"a":1}"#])
    func whatIsNoTextIsNil(value: String) async throws {
        let names = ["id", "link", "author", "publishedAt", "updatedAt", "summary", "content"].map { "\"\($0)\":\(value)" }
        #expect(try await item(#""title":"One","# + names.joined(separator: ",")) == FeedItem(id: "One", title: "One"))
    }

    @Test(arguments: [("12345678901234567890", "12345678901234567890"), ("1984", "1984"), ("1.5", "1.5")])
    func aNumberIsText(number: String, text: String) async throws {
        #expect(try await item(#""id":\#(number),"title":\#(number)"#) == FeedItem(id: text, title: text))
    }

    // MARK: IDs

    @Test func anItemWithoutAnIDGetsOneFromTheRest() async throws {
        let feed = try await read("""
            {"id":" post-1\\n","link":"/1","title":"One","publishedAt":"2026-12-18T10:00:00Z"}
            {"link":"/2","title":"Two","publishedAt":"2026-12-18T10:00:00Z"}
            {"link":"/3","title":"Three"}
            {"link":"/4"}
            {"title":"Five","publishedAt":"2026-12-18T10:00:00Z"}
            {"title":"Six"}
            {"summary":"No ID, link or title","publishedAt":"2026-12-18T10:00:00Z"}
            {"id":"post-8"}
            """)
        #expect(feed.items.map(\.id) == [
            "post-1", "https://example.com/2 2026-12-18T10:00:00Z", "https://example.com/3 Three", "https://example.com/4",
            "Five 2026-12-18T10:00:00Z", "Six", "post-8",
        ])
    }

    @Test func itemsWithTheSameIDShowOnce() async throws {
        let feed = try await read("""
            {"id":1,"title":"One"}
            {"id":2,"title":"Two"}
            {"id":"1","title":"One again"}
            """)
        #expect(feed.items.map(\.title) == ["One", "Two"])
    }

    @Test func aPageThatIsReadTwiceHasTheSameIDs() async throws {
        let script = try Script(#"echo '{"title":"One","link":"/1","publishedAt":"2026-12-18"}'; echo '{"title":"Two"}'"#)
        #expect(try await script.read() == script.read())
    }

    // MARK: Links

    @Test(arguments: [
        ("/a", "https://example.com/a"), ("b.html", "https://example.com/b.html"), ("https://other.example/x", "https://other.example/x"),
        ("//other.example/x", "https://other.example/x"), (#"\n https://other.example/x "#, "https://other.example/x"),
        ("/a?x=1&amp;y=2", "https://example.com/a?x=1&y=2"), ("/a?x=1&y=2", "https://example.com/a?x=1&y=2"),
        ("javascript:alert(1)", nil), ("file:///etc/hosts", nil), ("mailto:a@b.com", nil), ("https:a", nil),
    ] as [(String, String?)])
    func onlyWebLinksAreKept(link: String, expected: String?) async throws {
        let url = try await item(#""title":"One","link":"\#(link)""#).link
        #expect(url?.absoluteString == expected)
        #expect(url?.baseURL == nil)
    }

    @Test(arguments: [("https://example.com/news", "https://example.com/news"), ("file:///tmp/news.html", nil)] as [(String, String?)])
    func theWebsiteIsTheAddress(address: String, website: String?) async throws {
        let feed = try await read(#"{"title":"One"}"#, from: URL(string: address)!)
        #expect(feed == Feed(website: website.flatMap(URL.init(string:)), items: [FeedItem(id: "One", title: "One")]))
    }

    // MARK: Text and dates

    @Test(arguments: [
        ("Tom &amp; &#8220;co&#8221;", "Tom & “co”"), ("<a href='/ann'>Ann</a> <em>Lee</em>", "Ann Lee"),
        ("Array<Element>", "Array<Element>"), ("One\u{2028}Two", "One Two"), (#"One\n  Two"#, "One Two"),
    ])
    func aTitleAndAnAuthorArePlainText(printed: String, text: String) async throws {
        #expect(try await item(#""id":1,"title":"\#(printed)","author":"\#(printed)""#) == FeedItem(id: "1", title: text, author: text))
    }

    /// As from `cut -c`, which can cut in the middle of a character.
    @Test func halfACharacterLosesOnlyItself() async throws {
        let line = Data(#"{"title":"caf"#.utf8) + [0xC3] + Data(#"","link":"/1"}"#.utf8)
        let item = try #require(await Script("cat lines", files: ["lines": line]).read().items.first)
        #expect(item.title == "caf\u{FFFD}")
        #expect(item.link == URL(string: "https://example.com/1"))
    }

    @Test(arguments: [
        ("2026-12-18", "2026-12-18T00:00:00Z"), ("2026-12-18T10:00:00+01:00", "2026-12-18T09:00:00Z"),
        ("18 December 2026", "2026-12-18T00:00:00Z"), ("December 18, 2026", nil), ("2 days ago", nil), ("2026-02-31", nil),
    ] as [(String, String?)])
    func dates(printed: String, expected: String?) async throws {
        let item = try await item(#""id":1,"publishedAt":"\#(printed)","updatedAt":"\#(printed)""#)
        #expect(item == FeedItem(id: "1", publishedAt: expected.map(at), updatedAt: expected.map(at)))
    }
}
