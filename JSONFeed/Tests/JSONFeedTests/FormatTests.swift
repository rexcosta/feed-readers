import Foundation
import JSONFeed
import Testing

private let rss = #"<?xml version="1.0"?><rss version="2.0"><channel><title>News</title></channel></rss>"#
private let atom = #"<feed xmlns="http://www.w3.org/2005/Atom"/>"#
private let page = #"<html><code>{"version": "https://jsonfeed.org/version/1.1"}</code></html>"#

@Suite struct FormatTests {
    @Test(arguments: [
        (#"{"version": "https://jsonfeed.org/version/1"}"#, true), (#"{"version": "https://jsonfeed.org/version/2"}"#, true),
        (#"{"version": "http://www.jsonfeed.org/version/1.1"}"#, true), (#"{"version": "https:\/\/jsonfeed.org\/version\/1"}"#, true),
        (#"{"items": [{"id": "1"}], "title": "News", "version": "https://jsonfeed.org/version/1"}"#, true),
        (#"{"version": "https://jsonfeed.org/version/1", "title": "Cut o"#, true),
        (#"{"version": "https:\/\/jsonfeed.org\/version\/1", "title": "Cut o"#, true),
        (#"{"version": "1.1"}"#, false), (#"{"version": 1.1}"#, false), ("{}", false), ("[]", false),
        (#"[{"version": "https://jsonfeed.org/version/1"}]"#, false), (#"{"feed": {"version": "https://jsonfeed.org/version/1"}}"#, false),
        (#"{"text": "See https://jsonfeed.org/version/1"}"#, false), (#"{"title": "Cut o"#, false),
        (page, false), (rss, false), (atom, false), ("", false),
    ])
    func canReadLooksAtTheVersionOnly(text: String, canRead: Bool) {
        #expect(JSONReader().canRead(Data(text.utf8)) == canRead)
    }

    @Test(arguments: [rss, atom, page, #"{"version": "1.1"}"#, #"{"title": "Cut o"#, "[1, 2", ""])
    func anotherFormatIsTheWrongFormat(text: String) {
        #expect(throws: FeedError.wrongFormat) { try read(text) }
    }

    /// What comes after a `version` on line 2, and the line of the error.
    @Test(arguments: [
        ("\"items\": [{\"id\" \"1\"}]}", 3), ("\"title\": \"Say \"hi\"\"}", 3), ("\"items\": [\n{\"id\": \"1\"},\n}", 5),
        ("\"items\": [\n{\"id\": \"1\"},", 4), ("\"items\": [\n{\"title\": \"Cut o", 4), ("\"items\": []}\n<!-- cached -->", 4),
    ], [("", 0), ("\n\n", 2), ("\u{FEFF}", 0), ("\n\u{FEFF}\r\n", 2)])
    func brokenJSONSaysTheLine(rest: (text: String, line: Int), inFront: (text: String, lines: Int)) {
        let text = inFront.text + "{\n\"version\": \"https://jsonfeed.org/version/1.1\",\n" + rest.text
        #expect(JSONReader().canRead(Data(text.utf8)))
        #expect(throws: FeedError.brokenJSON(line: rest.line + inFront.lines)) { try read(text) }
    }

    /// Foundation reads 512 levels.
    @Test(.timeLimit(.minutes(1))) func levelsWithoutEndAreRefused() {
        let deep = String(repeating: "[", count: 100_000) + String(repeating: "]", count: 100_000)
        #expect(throws: FeedError.brokenJSON(line: 1)) { try read(json("\"_deep\": \(deep)")) }
    }

    @Test(arguments: ["\n", " \r\n\t", "\u{FEFF}", "\u{FEFF}\n", "\n\u{FEFF}"])
    func blankSpaceInFrontIsSkipped(inFront: String) throws {
        #expect(JSONReader().canRead(Data((inFront + json()).utf8)))
        #expect(try read(inFront + json(#""title": "News""#)).title == "News")
    }

    @Test func otherEncodingsAreRead() throws {
        let data = try #require(json(#""title": "café""#).data(using: .utf16))
        #expect(try JSONReader().read(data, from: address).title == "café")
    }

    /// Its first index isn't 0.
    @Test func aPartOfOtherDataIsRead() throws {
        let fine = Data(("Head" + json(#""title": "News""#)).utf8).dropFirst(4)
        #expect(try JSONReader().read(fine, from: address).title == "News")
        let broken = Data("\n\n\n\n{\n\"version\": \"https://jsonfeed.org/version/1\"\n".utf8).dropFirst(4)
        #expect(throws: FeedError.brokenJSON(line: 3)) { try JSONReader().read(broken, from: address) }
    }
}
