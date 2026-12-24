import Foundation

extension Element {
    /// Where the relative links in this element start: its `xml:base`, which can be relative too, or else that of the element around it.
    func base(in outer: URL) -> URL {
        attributes["xml:base"]?.trimmed.flatMap { URL(string: $0, relativeTo: outer)?.absoluteURL } ?? outer
    }

    /// The web page of a feed or an entry. Other links go to the feed itself, to comments or to a sound, for example.
    func webPage(base: URL) -> URL? {
        let links = all("link").filter { $0.attributes["rel", default: "alternate"] == "alternate" }
        let pages = links.filter { ["text/html", nil].contains($0.type) }
        return (pages + links).lazy.compactMap { $0.webLink(base: base) }.first
    }

    /// Where a `link` goes. Nil when that is not on the web, such as `javascript:` or `file:`, because the app will open it.
    private func webLink(base: URL) -> URL? {
        guard let href = attributes["href"]?.trimmed, let url = URL(string: href, relativeTo: self.base(in: base))?.absoluteURL,
              ["http", "https"].contains(url.scheme?.lowercased()), url.host()?.isEmpty == false else { return nil }
        return url
    }
}
