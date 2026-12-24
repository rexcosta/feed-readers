import Foundation

/// The elements that have no end tag in HTML.
private let withoutEndTag: Set = [
    "area", "base", "br", "col", "embed", "hr", "img", "input", "link", "meta", "param", "source", "track", "wbr",
]

extension Element {
    /// In lower case and without parameters: `text/html` for `text/html; charset=utf-8`.
    var type: String? { attributes["type"]?.split(separator: ";").first?.lowercased() }

    /// A title, a summary or a content as HTML. Nil when it is blank, or a file such as a picture.
    /// Markup that a feed forgot to escape stays markup, whatever the type.
    var html: String? {
        var html = ""
        switch type {
        case "html", "text/html":
            for child in children {
                if case .text(let text) = child { html += text } else { child.write(to: &html) }
            }
        case "xhtml", "application/xhtml+xml":
            for child in childrenInDiv { child.write(to: &html) }
        case let type? where type.contains("/") && !type.hasPrefix("text/"):
            return nil
        default:
            for child in children { child.write(to: &html) }
        }
        return html.allSatisfy(\.isWhitespace) ? nil : html
    }

    /// A title as plain text on one line.
    var plainText: String? { html.flatMap(plainText(ofHTML:)) }

    /// XHTML has a `div` around it that isn't part of the text. Some feeds leave it out.
    private var childrenInDiv: [Child] {
        let notBlank = children.filter { if case .text(let text) = $0 { text.trimmed != nil } else { true } }
        guard notBlank.count == 1, case .element(let div) = notBlank[0], div.name == "div" else { return children }
        return div.children
    }
}

extension Element.Child {
    /// Adds the text or the element to the end of `html`.
    fileprivate func write(to html: inout String) {
        switch self {
        case .text(let text):
            html += escaped(text)
        case .element(let element):
            html += "<\(element.name)"
            for (name, value) in element.attributes.sorted(by: { $0.key < $1.key }) {
                html += " \(name)=\"\(escaped(value, isInQuotes: true))\""
            }
            html += ">"
            for child in element.children { child.write(to: &html) }
            if !withoutEndTag.contains(element.name.lowercased()) { html += "</\(element.name)>" }
        }
    }
}

private func escaped(_ text: String, isInQuotes: Bool = false) -> String {
    var html = ""
    for scalar in text.unicodeScalars {
        switch scalar {
        case "&": html += "&amp;"
        case "<": html += "&lt;"
        case ">": html += "&gt;"
        case "\"" where isInQuotes: html += "&quot;"
        default: html.unicodeScalars.append(scalar)
        }
    }
    return html
}
