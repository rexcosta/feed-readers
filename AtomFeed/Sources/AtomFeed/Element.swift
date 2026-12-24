/// An element of a feed, with what is in it.
struct Element {
    enum Child {
        case element(Element)
        case text(String)
    }

    /// Without the prefix of its namespace.
    let name: String
    /// Whether it is in the namespace of Atom.
    let isAtom: Bool
    let attributes: [String: String]
    var children: [Child] = []

    /// The text right in this element.
    var text: String {
        children.map { if case .text(let text) = $0 { text } else { "" } }.joined()
    }

    /// The elements of Atom with this name right in this element.
    func all(_ name: String) -> [Element] {
        children.compactMap { child in
            if case .element(let element) = child, element.isAtom, element.name == name { element } else { nil }
        }
    }

    func first(_ name: String) -> Element? { all(name).first }
}
