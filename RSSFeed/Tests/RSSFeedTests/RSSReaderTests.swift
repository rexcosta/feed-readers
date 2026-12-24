import Foundation
import Testing
import RSSFeed

/// The data as a whole: which data is a feed, how it is encoded, and what happens when it can't be read.
@Suite struct RSSReaderTests {
    @Test(arguments: [
        (#"<rss version="2.0"/>"#, true),
        (#"<?xml version="1.0"?><rss version="0.91"><channel><title>Cut of"#, true),
        (#"<feed xmlns="http://www.w3.org/2005/Atom"/>"#, false),
        ("<html/>", false),
        (#"<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/>"#, false),
        (#"{"version": "1.1"}"#, false),
        ("", false),
    ])
    func canReadLooksAtTheRootOnly(text: String, canRead: Bool) {
        #expect(RSSReader().canRead(Data(text.utf8)) == canRead)
    }

    @Test(arguments: [#"<feed xmlns="http://www.w3.org/2005/Atom"/>"#, "<html><br></html>", #"{"version": "1.1"}"#, ""])
    func anotherFormatIsTheWrongFormat(text: String) {
        #expect(throws: FeedError.wrongFormat) { try read(text) }
    }

    @Test(arguments: [("", 4), ("\n\n", 6)])
    func brokenXMLSaysTheLine(start: String, line: Int) {
        let xml = """
            <?xml version="1.0"?>
            <rss version="2.0">
            <channel>
            <title>News</link>
            </channel>
            </rss>
            """
        #expect(throws: FeedError.brokenXML(line: line)) { try read(start + xml) }
    }

    @Test(arguments: ["\n", " \r\n\t", "\u{FEFF}", "\u{FEFF}\n"])
    func blankSpaceBeforeTheDeclarationIsSkipped(start: String) throws {
        let xml = start + rss("<title>News</title>")
        #expect(RSSReader().canRead(Data(xml.utf8)))
        #expect(try read(xml).title == "News")
    }

    @Test func otherEncodingsAreRead() throws {
        let start = #"<?xml version="1.0" encoding="ISO-8859-1"?><rss version="2.0"><channel><title>caf"#
        let data = Data(start.utf8) + [0xE9] + Data("</title></channel></rss>".utf8)
        #expect(try RSSReader().read(data, from: address).title == "café")
    }

    @Test func longTextInManyPiecesIsWhole() throws {
        let xml = String(repeating: "é &amp; 日&#8217;🎉 &lt;b&gt;x&lt;/b&gt;\n", count: 20_000)
        let html = String(repeating: "é & 日’🎉 <b>x</b>\n", count: 20_000)
        #expect(try item("<guid>post-1</guid><content:encoded>\(xml)</content:encoded>").content == html)
        #expect(try item("<guid>post-1</guid><content:encoded><![CDATA[\(html)]]></content:encoded>").content == html)
    }

    @Test func entitiesOfAFileAreNotLoaded() throws {
        let file = FileManager.default.temporaryDirectory.appending(path: "RSSFeedTests-\(UUID().uuidString).txt")
        // XMLParser loses the text of an entity up to the first `&`, so the word alone would be missing even from a loaded file.
        try Data("A &amp; SECRET".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let xml = """
            <!DOCTYPE rss [<!ENTITY file SYSTEM "\(file.absoluteString)">]>
            <rss version="2.0"><channel><title>News &file;</title>
            <item><guid>post-1</guid><title>One &file;</title><description>&file;</description></item></channel></rss>
            """
        let result = Result { try read(xml) }
        #expect(!String(describing: result).contains("SECRET"))
    }

    @Test(.timeLimit(.minutes(1)))
    func entitiesWithoutEndFailFast() {
        let entities = (1...10).map { level in
            #"<!ENTITY e\#(level) "\#(String(repeating: "&e\(level - 1);", count: 10))">"#
        }
        let xml = #"<!DOCTYPE rss [<!ENTITY e0 "ha">\#(entities.joined())]><rss version="2.0"><channel><title>&e10;</title></channel></rss>"#
        #expect(throws: FeedError.brokenXML(line: 1)) { try read(xml) }
    }

    @Test func aDefaultNamespaceIsFine() throws {
        let xml = """
            <rss version="2.0" xmlns="http://backend.userland.com/rss2"><channel><title>News</title><link>https://example.com</link>
            <item><guid>post-1</guid><title>One</title></item></channel></rss>
            """
        #expect(RSSReader().canRead(Data(xml.utf8)))
        #expect(try read(xml) == Feed(title: "News", website: URL(string: "https://example.com"), items: [FeedItem(id: "post-1", title: "One")]))
    }
}
