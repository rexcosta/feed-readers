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

    @Test(arguments: [
        ("Q&A: is 1 < 2?", "Q&amp;A: is 1 &lt; 2?"), (#"One\nTwo\r\nThree"#, "One<br>Two<br>Three"), ("Array<Element>", "Array&lt;Element&gt;"),
        ("Don&#8217;t &hellip; &#x2026;", "Don&#8217;t &hellip; &#x2026;"), ("a & b &; c &#; &no end", "a &amp; b &amp;; c &amp;#; &amp;no end"),
        ("<\u{338}b>", "&lt;\u{338}b&gt;"),
    ])
    func plainTextBecomesHTML(inFeed: String, html: String) throws {
        let item = try item("\"summary\": \"\(inFeed)\", \"content_text\": \"\(inFeed)\"")
        #expect(item == FeedItem(id: "1", summary: html, content: html))
    }

    @Test func onlyASummaryCanBeHTMLAlready() throws {
        let html = "<p>Q&A, One<br>Two</p>"
        let item = try item("\"summary\": \"\(html)\", \"content_text\": \"\(html)\"")
        #expect(item == FeedItem(id: "1", summary: html, content: "&lt;p&gt;Q&amp;A, One&lt;br&gt;Two&lt;/p&gt;"))
    }

    @Test(arguments: [
        (#""content_text": "Text", "content_html": "<p>1 & 2</p>""#, "<p>1 & 2</p>"), (#""content_text": "Text", "content_html": " \n""#, "Text"),
        (#""content_text": "Text", "content_html": 5"#, "Text"), (#""content_text": "Text""#, "Text"), (#""summary": "Text""#, nil),
    ] as [(String, String?)])
    func theContentIsTheHTMLOrElseTheText(keys: String, content: String?) throws {
        #expect(try item(keys).content == content)
    }

    @Test(arguments: ["", #" \n\t "#])
    func blankTextIsNil(blank: String) throws {
        let feed = try read(json("\"title\": \"\(blank)\"", items: """
            {
                "id": "1", "title": "\(blank)", "authors": [{"name": "\(blank)"}],
                "summary": "\(blank)", "content_html": "\(blank)", "content_text": "\(blank)"
            }
            """))
        #expect(feed == Feed(items: [FeedItem(id: "1")]))
    }

    @Test(.timeLimit(.minutes(1))) func longTextsAreRead() throws {
        let count = 50_000
        let inFeed = String(repeating: #"a<&\n"#, count: count)
        let item = try item("\"title\": \"\(inFeed)\", \"content_text\": \"\(inFeed)\"")
        #expect(item.title == Array(repeating: "a<&", count: count).joined(separator: " "))
        #expect(item.content == String(repeating: "a&lt;&amp;<br>", count: count))
    }
}
