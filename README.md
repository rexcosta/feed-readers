# feed-readers

A Swift package that reads news feeds, for a Mac app or a command-line tool. Give it the data of a feed, and it gives you the title, the website and the items of that feed. It has two products, one for each format:

- **`RSSFeed`** reads RSS, of any version whose root element is `rss`.
- **`AtomFeed`** reads Atom.

Each one stands on its own, so an app imports only the ones it needs. Both have the same API and use nothing but Foundation. They read the feeds that exist, not only the ones that follow the standard.

## Requirements

- macOS 14 or later
- Swift 6.2 or later

## Choose your readers

Add the package to your `Package.swift`, with a product for each format you want to read:

```swift
dependencies: [.package(url: "https://github.com/rexcosta/feed-readers", branch: "main")],
targets: [
    .target(name: "YourTarget", dependencies: [
        .product(name: "RSSFeed", package: "feed-readers"),
        .product(name: "AtomFeed", package: "feed-readers"),
    ]),
]
```

Leave out the line of a reader you don't need, and it isn't built. In an Xcode project, choose **File > Add Package Dependencies…**, paste the address of the repository, and choose a target for each reader you want.

The package has no tagged version yet, so this follows `main`. When a version is tagged, use `from: "<version>"` in place of `branch: "main"`. For a copy on your Mac, use `.package(path: "../feed-readers")`.

## Read a feed

```swift
import Foundation
import RSSFeed

let address = URL(string: "https://developer.apple.com/news/rss/news.rss")!
let (data, _) = try await URLSession.shared.data(from: address)

let feed = try RSSReader().read(data, from: address)
print(feed.title ?? "No title")
for item in feed.items {
    print(item.title ?? "No title", item.link?.absoluteString ?? "")
}
```

For Atom, import `AtomFeed` and use `AtomReader`. Each reader has two methods:

- `canRead(_:)` says whether the data is a feed in its format. It looks at the root element only.
- `read(_:from:)` gives the `Feed`. The address is where the data came from, and makes relative links absolute. It throws a `FeedError`, as a typed throw: `wrongFormat` when the data isn't a feed in this format, and `brokenXML(line:)` when the XML has an error.

The readers don't download anything: your app gets the data, as in the example.

## What you get

| | RSS | Atom |
| --- | --- | --- |
| **`Feed`** | | |
| `title` | `title` | `title` |
| `website` | `link` | `link`, the one to the web page |
| `items` | each `item` | each `entry` |
| **`FeedItem`** | | |
| `id` | `guid` | `id` |
| `title` | `title` | `title` |
| `link` | `link`, or else a `guid` that is a permalink | `link`, the one to the web page |
| `author` | `dc:creator`, or else `author` | `author` of the entry, or else of its `source` or of the feed |
| `publishedAt` | `pubDate`, or else `dc:date` | `published` |
| `updatedAt` | `atom:updated` | `updated` |
| `summary` | `description` | `summary` |
| `content` | `content:encoded` | `content` |

- **What a feed leaves out is nil.** Mastodon and Bluesky send items without a title, for example, and GitHub's releases have only `updatedAt`. A date that can't be read is nil too.
- **`id` is always there**, and no two items of a feed have the same one: when two do, only the first stays. For an item without its own, the reader makes one from the link, the date and the title. An item with no ID, link or title is left out.
- **`title` and `author`** are text on one line. A title has no HTML formatting left, and an author is as the feed has it. Either can still have a `<` in it, so escape both before you put them in HTML.
- **`link` and `website`** are absolute, and always `http` or `https`.
- **`summary` and `content`** are HTML, as the feed sent it. Nothing in it was removed or made safe, so clean it before you show it in a web view. Relative links in it stay relative.

The readers don't read RSS 1.0 (`rdf:RDF`) or JSON Feed. They skip pictures, categories and the sound files of podcasts.

## Use both readers

Each reader has its own `Feed`, `FeedItem` and `FeedError`, with the same properties. In a file that imports both, write the module first, as in `RSSFeed.FeedItem`. To treat the two formats alike, turn the items of both into a type of your own:

```swift
import AtomFeed
import Foundation
import RSSFeed

struct Article {
    var title: String?
    var link: URL?
    var date: Date?
}

extension Article {
    init(_ item: RSSFeed.FeedItem) {
        self.init(title: item.title, link: item.link, date: item.publishedAt ?? item.updatedAt)
    }

    init(_ item: AtomFeed.FeedItem) {
        self.init(title: item.title, link: item.link, date: item.publishedAt ?? item.updatedAt)
    }
}

func articles(in data: Data, from address: URL) throws -> [Article] {
    if RSSReader().canRead(data) {
        try RSSReader().read(data, from: address).items.map { Article($0) }
    } else {
        try AtomReader().read(data, from: address).items.map { Article($0) }
    }
}
```

## Tests

```sh
swift test
```

This runs the tests of both readers. If they don't compile because `TestingMacros` isn't found, put `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` in front of `swift test`: the Command Line Tools alone can't build them. The tests don't need the network.
