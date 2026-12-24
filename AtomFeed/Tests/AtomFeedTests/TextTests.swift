import AtomFeed
import Foundation
import Testing

@Suite struct TextTests {
    @Test(arguments: [
        (nil, "Array&lt;Element&gt;", "Array<Element>"),
        ("text", "Tom &amp;amp; Jerry", "Tom &amp; Jerry"),
        ("html", "&lt;b&gt;Bold&lt;/b&gt; &amp;amp; more", "Bold & more"),
        ("html", "Array&amp;lt;Element&amp;gt;", "Array<Element>"),
        ("html", "One&lt;BR&gt;Two", "One Two"),
        ("html", "Don&amp;#8217;t &amp;#x2026; &amp;eacute;", "Don’t … é"),
        ("text/html", "&lt;i&gt;Hi&lt;/i&gt;", "Hi"),
        ("xhtml", #"<div xmlns="http://www.w3.org/1999/xhtml">Less: <em>&lt;</em></div>"#, "Less: <"),
        ("xhtml", #"<div xmlns="http://www.w3.org/1999/xhtml"><p>One</p><p>Two</p></div>"#, "One Two"),
        (nil, "\n  Two\n  lines  \n", "Two lines"),
    ] as [(String?, String, String)])
    func titlesArePlainText(type: String?, inFeed: String, title: String) throws {
        let element = element("title", type: type, inFeed)
        #expect(try item(element).title == title)
        #expect(try feed(element).title == title)
    }

    @Test(arguments: [
        ("a&nbsp;b &unknown; c", "a b &unknown; c"), ("&lt;b&gt; &quot;x&quot; &apos;y&apos;", #"<b> "x" 'y'"#),
        ("&laquo;S&atilde;o&raquo; &Agrave; &frac12; &times; &yuml;", "«São» À ½ × ÿ"),
        ("&ndash; &mdash; &lsquo;a&rsquo; &ldquo;b&rdquo; &hellip; &bull; &trade; &euro;", "– — ‘a’ “b” … • ™ €"),
        ("&#x1F600; &#X41; &#0; &#xD800; &#99999999999; &amp;#65; AT&T", "😀 A &#0; &#xD800; &#99999999999; &#65; AT&T"),
    ])
    func entitiesOfHTMLAreReadOnce(html: String, title: String) throws {
        #expect(try item("<title type=\"html\"><![CDATA[\(html)]]></title>").title == title)
    }

    @Test(arguments: [
        (#"<a title="a > b" href='c'>Link</a>"#, "Link"), ("<b>Bo</b>ld<!-- no -->", "Bold"), ("<P\nclass=x>One</P><p>Two</p>", "One Two"),
        ("1 < 2 and 3 > 2", "1 < 2 and 3 > 2"), ("a <- b <3 <>", "a <- b <3 <>"), ("a <b and no end", "a <b and no end"), ("<b></b>", nil),
    ] as [(String, String?)])
    func onlyTagsAreRemovedFromHTML(html: String, title: String?) throws {
        #expect(try item("<title type=\"html\"><![CDATA[\(html)]]></title>").title == title)
    }

    @Test(arguments: [
        (nil, "1 &lt; 2 &amp; 3", "1 &lt; 2 &amp; 3"), ("text", "1 &lt; 2 &amp; 3", "1 &lt; 2 &amp; 3"),
        ("html", "&lt;p&gt;Hi&lt;/p&gt;", "<p>Hi</p>"), ("text/html", "&lt;p&gt;Hi&lt;/p&gt;", "<p>Hi</p>"),
        (
            "xhtml", #"<div xmlns="http://www.w3.org/1999/xhtml"><p>Hi <a href="x?a=1&amp;b=2">there</a><br/></p><span/></div>"#,
            #"<p>Hi <a href="x?a=1&amp;b=2">there</a><br></p><span></span>"#
        ),
        ("image/png", "iVBORw0KGgo=", nil),
    ] as [(String?, String, String?)])
    func summaryAndContentAreHTML(type: String?, inFeed: String, html: String?) throws {
        #expect(try item(element("summary", type: type, inFeed)).summary == html)
        #expect(try item(element("content", type: type, inFeed)).content == html)
    }

    @Test func aContentInAnotherPlaceIsNil() throws {
        #expect(try item(#"<content type="audio/mpeg" src="https://example.com/a.mp3"/>"#).content == nil)
        #expect(try item(#"<content type="text/html" src="https://example.com/a.html"/>"#).content == nil)
    }

    @Test(arguments: [
        (#"<div><img src="a.png" alt="&quot;1 &lt; 2&quot;"/>1 &lt; 2 &gt; 0 &amp;amp; "x"</div>"#,
         #"<img alt="&quot;1 &lt; 2&quot;" src="a.png">1 &lt; 2 &gt; 0 &amp;amp; "x""#),
        ("\n  <x:div><x:p>One</x:p></x:div>\n", "<p>One</p>"),
        ("<p>One</p><div>Two</div>", "<p>One</p><div>Two</div>"), ("One <div>Two</div>", "One <div>Two</div>"),
        ("<div>One<BR/>Two</div>", "One<BR>Two"),
    ])
    func xhtmlBecomesHTML(inFeed: String, html: String) throws {
        let content = #"<content type="xhtml" xmlns:x="http://www.w3.org/1999/xhtml">\#(inFeed)</content>"#
        #expect(try item(content).content == html)
    }

    /// A feed that forgot to escape its markup, or to say that it is XHTML.
    @Test(arguments: [nil, "text", "html", "xhtml"])
    func markupThatIsNotEscapedIsKept(type: String?) throws {
        let inFeed = "Some <b>bold</b> text"
        let item = try item(element("title", type: type, inFeed) + element("content", type: type, inFeed))
        #expect(item.title == "Some bold text")
        #expect(item.content == "Some <b>bold</b> text")
    }

    @Test(arguments: [
        ("HTML", "&lt;p&gt;Hi&lt;/p&gt;", "<p>Hi</p>"), ("text/html; charset=utf-8", "&lt;p&gt;Hi&lt;/p&gt;", "<p>Hi</p>"),
        ("application/xhtml+xml", "<div><p>Hi</p></div>", "<p>Hi</p>"),
        ("text/plain", "1 &lt; 2", "1 &lt; 2"), ("", "1 &lt; 2", "1 &lt; 2"),
    ])
    func otherNamesOfTheTypesAreRead(type: String, inFeed: String, html: String) throws {
        #expect(try item(element("content", type: type, inFeed)).content == html)
    }

    @Test(arguments: ["", " \n\t ", "<![CDATA[ ]]>"], [nil, "html", "xhtml"])
    func blankTextIsNil(blank: String, type: String?) throws {
        let feed = try feed("""
            \(element("title", type: type, blank))
            <entry>
                <id>1</id>\(element("title", type: type, blank))<author><name>\(blank)</name></author>
                \(element("summary", type: type, blank))\(element("content", type: type, blank))
            </entry>
            """)
        #expect(feed == Feed(items: [FeedItem(id: "1")]))
    }

    // MARK: Long and deep

    /// `XMLParser` gives each `&lt;` in a piece of its own.
    @Test(.timeLimit(.minutes(1))) func longTextInManyPiecesIsRead() throws {
        let count = 200_000
        let inFeed = String(repeating: "a&lt;", count: count)
        let item = try item("<title>\(inFeed)</title><content>\(inFeed)</content>")
        #expect(item.title == String(repeating: "a<", count: count))
        #expect(item.content == inFeed)
    }

    /// No tag ends in these, so all of the text stays.
    @Test(.timeLimit(.minutes(1)), arguments: ["<" + String(repeating: "a", count: 200_000), String(repeating: "<a '\"", count: 50_000)])
    func aLongTitleWithoutTheEndOfATagIsRead(html: String) throws {
        #expect(try item("<title type=\"html\"><![CDATA[\(html)]]></title>").title == html)
    }

    /// `XMLParser` has no limit for elements in elements.
    @Test(.timeLimit(.minutes(1))) func textInVeryDeepMarkupIsRead() throws {
        let count = 100_000
        let deep = String(repeating: "<b>", count: count) + "Deep" + String(repeating: "</b>", count: count)
        let feed = try feed("<entry><id>1</id><title>\(deep)</title>\(deep)</entry><entry><id>2</id><title>Next</title></entry>")
        #expect(feed.items.map(\.title) == ["Deep", "Next"])
    }
}
