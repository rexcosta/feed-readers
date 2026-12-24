import Foundation
import Testing
import RSSFeed

@Suite struct TitleTests {
    @Test(arguments: [
        ("Tom &amp; Jerry", "Tom & Jerry"),
        ("Tom &amp;amp; Jerry", "Tom & Jerry"),
        (#"<![CDATA[<b>Bold</b> <a href="x">move</a>]]>"#, "Bold move"),
        ("<![CDATA[One<br/>Two]]>", "One Two"),
        ("<![CDATA[Array<Element> in Swift]]>", "Array<Element> in Swift"),
        ("<![CDATA[What <S> means]]>", "What <S> means"),
        ("<![CDATA[Use &lt;b&gt; for bold]]>", "Use <b> for bold"),
        ("Don&amp;#8217;t &amp;#x2026;", "Don’t …"),
        ("Not&amp;iacute;cias &amp;ndash; S&amp;atilde;o", "Notícias – São"),
        ("a&amp;nbsp;b &amp;unknown; c", "a b &unknown; c"),
        ("\n    Two\n    lines  \n", "Two lines"),
        ("<![CDATA[<b></b>]]>", nil),
    ] as [(String, String?)])
    func titlesArePlainText(inTheFeed: String, title: String?) throws {
        let feed = try read(rss("<title>\(inTheFeed)</title><item><guid>post-1</guid><title>\(inTheFeed)</title></item>"))
        #expect(feed.title == title)
        #expect(feed.items.map(\.title) == [title])
    }

    @Test(arguments: [
        "1 < 2 && 3 > 2", "if a <b", "Use <dialog>, not <div>", "AT&T; and R&D", "&#0; &#xD800; &#99999999999; &#x; &;", "<BR>",
    ])
    func whatIsNeitherATagNorAnEntityStays(title: String) throws {
        #expect(try item("<title><![CDATA[\(title)]]></title>").title == title)
    }

    @Test(arguments: [
        ("<p>One</p><p>Two</p>", "One Two"), ("H<sub>2</sub>O", "H2O"), ("<a\nhref='x'>move</a >", "move"), ("&amp;lt;", "&lt;"),
        ("&yuml;&times;&#X41;", "ÿ×A"),
    ])
    func tagsAndEntitiesAreReadOnce(html: String, title: String) throws {
        #expect(try item("<title><![CDATA[\(html)]]></title>").title == title)
    }

    /// Work that grows with the square of the length would take hours here.
    @Test(.timeLimit(.minutes(1)), arguments: ["<a \"", "&#", "<b>&"])
    func aTitleWithoutEndIsFast(piece: String) throws {
        let title = String(repeating: piece, count: 100_000)
        #expect(try item("<guid>post-1</guid><title><![CDATA[\(title)]]></title>").title != nil)
    }
}
