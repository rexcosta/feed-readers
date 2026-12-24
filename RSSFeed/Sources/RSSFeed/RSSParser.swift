import Foundation

/// The texts of a channel or an item, as the feed has them. An element can be there more than once.
typealias Texts = [Field: [String]]

/// An element of a channel or an item that the reader uses.
enum Field {
    case title, link, author, creator, pubDate, dcDate, updated, description, encoded
    /// A `guid` that may be the link, and one that says `isPermaLink="false"`.
    case permalink, guid

    /// `own` is the namespace of RSS's own elements.
    init?(_ name: String, in namespace: String, own: String, attributes: [String: String]) {
        switch (namespace, name) {
        case (own, "title"): self = .title
        case (own, "link"): self = .link
        case (own, "guid"): self = attributes["isPermaLink"]?.lowercased() == "false" ? .guid : .permalink
        case (own, "author"): self = .author
        case (own, "pubDate"): self = .pubDate
        case (own, "description"): self = .description
        case ("http://purl.org/dc/elements/1.1/", "creator"): self = .creator
        case ("http://purl.org/dc/elements/1.1/", "date"): self = .dcDate
        case ("http://purl.org/rss/1.0/modules/content/", "encoded"): self = .encoded
        case ("http://www.w3.org/2005/Atom", "updated"): self = .updated
        default: return nil
        }
    }
}

/// Goes through the XML of a feed, and gathers the texts of its channel and its items.
final class RSSParser: NSObject, XMLParserDelegate {
    private(set) var isRSS = false
    private(set) var channel: Texts = [:]
    private(set) var items: [Texts] = []

    private enum Element {
        case rss, channel, item, field(Field), other
    }

    private static let blankBytes = Set(" \t\r\n\u{FEFF}".utf8)

    private let stopsAtRoot: Bool
    /// The namespace of the root, which is usually none.
    private var ownNamespace = ""
    /// From the root to the innermost one.
    private var openElements: [Element] = []
    /// What the open field holds so far, with the text of the elements in it. Nil outside of a field.
    private var text: String?
    private var errorLine: Int?

    init(stopsAtRoot: Bool = false) {
        self.stopsAtRoot = stopsAtRoot
    }

    func parse(_ data: Data) throws(FeedError) {
        // XMLParser fails when there is blank space before the XML declaration.
        let blank = data.prefix { Self.blankBytes.contains($0) }
        let parser = XMLParser(data: data.dropFirst(blank.count))
        parser.delegate = self
        parser.shouldProcessNamespaces = true
        parser.shouldResolveExternalEntities = false
        parser.externalEntityResolvingPolicy = .never
        let isComplete = parser.parse()

        guard isRSS else { throw .wrongFormat }
        guard isComplete else {
            throw .brokenXML(line: blank.count { $0 == UInt8(ascii: "\n") } + (errorLine ?? parser.lineNumber))
        }
    }

    // MARK: XMLParserDelegate

    func parser(
        _ parser: XMLParser, didStartElement localName: String, namespaceURI: String?, qualifiedName: String?, attributes: [String: String]
    ) {
        let namespace = namespaceURI ?? ""
        // A prefix that the feed doesn't declare gives no namespace. It stays in the name, or `media:title` would be RSS's own `title`.
        let name = namespace.isEmpty ? qualifiedName ?? localName : localName

        guard let parent = openElements.last else {
            isRSS = name == "rss"
            ownNamespace = namespace
            openElements = [.rss]
            if stopsAtRoot || !isRSS { parser.abortParsing() }
            return
        }

        let isOwn = namespace == ownNamespace
        let element: Element =
            switch parent {
            case .rss where isOwn && name == "channel": .channel
            case .channel where isOwn && name == "item": .item
            case .channel, .item: Field(name, in: namespace, own: ownNamespace, attributes: attributes).map(Element.field) ?? .other
            default: .other
            }
        if case .item = element { items.append([:]) }
        if case .field = element { text = "" }
        openElements.append(element)
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        text?.append(string)
    }

    func parser(_ parser: XMLParser, didEndElement localName: String, namespaceURI: String?, qualifiedName: String?) {
        guard case .field(let field) = openElements.popLast(), let text else { return }
        if case .item = openElements.last {
            items[items.count - 1][field, default: []].append(text)
        } else {
            channel[field, default: []].append(text)
        }
        self.text = nil
    }

    func parser(_ parser: XMLParser, parseErrorOccurred error: any Error) {
        // The line is right only here: after an error, XMLParser still goes on to the last line.
        errorLine = errorLine ?? parser.lineNumber
    }
}
