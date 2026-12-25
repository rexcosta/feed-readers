# feed-readers

A Swift package that reads news feeds, for a Mac app or a command-line tool. Give it the data of a feed, and it gives you the title, the website and the items of that feed. For a website without a feed, give it a script. It has four products:

- **`RSSFeed`** reads RSS, of any version whose root element is `rss`.
- **`AtomFeed`** reads Atom.
- **`JSONFeed`** reads JSON Feed, of any version.
- **`ScriptFeed`** runs a bash script of yours, which picks the items out of a web page.

Each one stands on its own, so an app imports only the ones it needs. `RSSFeed`, `AtomFeed` and `JSONFeed` have the same API and use nothing but Foundation. They read the feeds that exist, not only the ones that follow the standard. `ScriptFeed` gives items with the same properties, and runs the script with [swift-subprocess](https://github.com/swiftlang/swift-subprocess).

## Requirements

- macOS 14 or later
- Swift 6.2 or later

## Choose your readers

Add the package to your `Package.swift`, with a product for each reader you want:

```swift
dependencies: [.package(url: "https://github.com/rexcosta/feed-readers", from: "2.0.0")],
targets: [
    .target(name: "YourTarget", dependencies: [
        .product(name: "RSSFeed", package: "feed-readers"),
        .product(name: "AtomFeed", package: "feed-readers"),
        .product(name: "JSONFeed", package: "feed-readers"),
        .product(name: "ScriptFeed", package: "feed-readers"),
    ]),
]
```

Leave out the line of a reader you don't need, and it isn't built. SwiftPM downloads swift-subprocess in any case, but builds it only for `ScriptFeed`. In an Xcode project, choose **File > Add Package Dependencies…**, paste the address of the repository, and choose a target for each reader you want.

`from: "2.0.0"` takes the newest `2.x` version. To follow `main` instead, use `branch: "main"`. For a copy on your Mac, use `.package(path: "../feed-readers")`.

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

For Atom, import `AtomFeed` and use `AtomReader`. For JSON Feed, import `JSONFeed` and use `JSONReader`. All three readers have two methods:

- `canRead(_:)` says whether the data is a feed in its format. It looks at the root element only, or at the `version` of a JSON Feed.
- `read(_:from:)` gives the `Feed`. The address is where the data came from, and makes relative links absolute. It throws a `FeedError`, as a typed throw: `wrongFormat` when the data isn't a feed in this format, `brokenXML(line:)` when the XML has an error, and `brokenJSON(line:)` when the JSON has one.

`brokenJSON` is new in version 2.0. An app that switches over every error has to add it: `case .brokenXML(let line), .brokenJSON(let line):`.

None of them downloads anything: your app gets the data, as in the example.

## Read a website without a feed

Write a bash script that reads a page of the website and prints its items as JSON, one on each line. This one is for a made-up website:

```bash
#!/bin/bash
set -euo pipefail

page=$(curl -fsSL "$1")
get() { printf '<meta charset=utf-8>%s' "$page" | xmllint --html --xpath "$1" - 2>/dev/null; }

count=$(get 'count(//article)')
if [ "$count" = 0 ]; then echo "Found no articles on the page" >&2; exit 1; fi

for ((i = 1; i <= count; i++)); do
  article="(//article)[$i]"
  jq -nc \
    --arg title "$(get "string($article//h2)")" \
    --arg link "$(get "string($article//h2/a/@href)")" \
    --arg date "$(get "string($article//time/@datetime)")" \
    '{$title, $link, publishedAt: $date}'
done
```

For each article, it prints a line such as this one:

```json
{"title":"Tom & \"co\" open a shop","link":"/news/one?ref=list&n=1","publishedAt":"2026-12-18"}
```

For another website, change the paths, such as `//article` and `//h2/a/@href`. For a website with a JSON API, a script is even shorter:

```bash
#!/bin/bash
set -euo pipefail

curl -fsSL "$1" | jq -c '.posts[] | {id, title, link: .url, publishedAt: .date}'
```

`ScriptReader` runs the script and gives you the items:

```swift
import Foundation
import ScriptFeed

let script = URL(filePath: "/Users/me/Scripts/example-news.sh")
let website = URL(string: "https://example.com/news")!

do {
    let feed = try await ScriptReader().read(script, from: website)
    for item in feed.items {
        print(item.title ?? "No title", item.link?.absoluteString ?? "")
    }
} catch .failed(let exitCode, let message) {
    print("The script ended with \(exitCode):", message ?? "no message")
}
```

**Run only scripts you trust.** A script can do on the Mac whatever your app can.

**An app with the App Sandbox** can run a script only from its own bundle or container, so copy it there first. Any other ends with 126 and "Operation not permitted". In such an app, bash can't use `<<` and `<<<`. Use a pipe instead, as the first script does.

### Write a script

- **Each line is one item**, as a JSON object with the names of `FeedItem`, such as `title` and `publishedAt`. All of them are optional, but an item needs an `id`, a `link` or a `title`. `jq` makes every text safe for JSON. Keep its `-c`: without it, one item takes several lines. A line that isn't an item is left out without an error, so don't print a list with brackets and commas.
- **`$1` is the address** that you give to `read`. It also makes relative links absolute. The script runs in its own folder, so it can use the files next to it.
- **`set -euo pipefail` and the check for no articles** make an error of a page that is gone or has a new design. Without them, it looks like a website without news.
- **`<meta charset=utf-8>`** tells `xmllint` that the page is in UTF-8. Without it, "Café" can become "CafÃ©".
- **For the newest items only**, let `jq` choose them: `.posts[:20][]`. With `| head -n 20`, `jq` can't print the rest, and `pipefail` makes an error of that: the script ends with 141.
- **Programs that the script starts with `&`** need a `wait` at the end. When the script ends, they are stopped, and what they didn't print yet is lost.
- **A date** is written like `2026-12-18`, `2026-12-18T10:00:00+01:00` or `18 December 2026`. Turn any other into one of these: a Unix time with `todate` in `jq`, and "December 18, 2026" with `LC_ALL=C date -j -f '%B %d, %Y' "$date" +%F`.
- **An `id`** has to be the same each time the script runs, and different for each item. Without one, the reader makes it from the link and the date, and the title takes the place of one that is missing. So print an `id` when the script works out the date from "2 days ago", and when several items have the same link.
- **The programs of macOS** are enough: `bash` 3.2, `curl`, `xmllint` and `jq`. macOS 14 has no `jq` yet: install it there with Homebrew, and the script finds it.

To try a script, go to its folder in Terminal and run it as the reader does: `/bin/bash example-news.sh https://example.com/news; echo $?`. The last line is the exit code, and has to be 0.

### When a script fails

`read` throws a `ScriptError`, as a typed throw:

- `failed(exitCode:message:)` when the script ends with an exit code other than 0. The message is what it wrote to standard error, or nil when it wrote nothing. For a page that is gone, both scripts above give 22 and `curl: (22) The requested URL returned error: 404`. As in Terminal, 126 means that the script can't be started, 127 that it or a program in it isn't there, and 128 plus a number that a signal with this number ended it.
- `wrongFormat` when it printed something, but no item. A script that prints nothing gives a feed without items.
- `timedOut` when it took more than 60 seconds. `ScriptReader(timeout: 10)` gives it 10.
- `tooLarge` when it printed more than 10 MB.
- `cancelled` when the task was cancelled.

A script that takes too long, prints too much or is cancelled is stopped with the programs it started. They have 2 seconds to clean up.

At most 8 scripts run at the same time. The others wait, and the time of each one starts when it does.

## What you get

| | RSS | Atom | JSON Feed | Script |
| --- | --- | --- | --- | --- |
| **`Feed`** | | | | |
| `title` | `title` | `title` | `title` | — |
| `website` | `link` | `link`, the one to the web page | `home_page_url` | the address you give |
| `items` | each `item` | each `entry` | `items` | each line |
| **`FeedItem`** | | | | |
| `id` | `guid` | `id` | `id` | `id` |
| `title` | `title` | `title` | `title` | `title` |
| `link` | `link`, or else a `guid` that is a permalink | `link`, the one to the web page | `url`, or else `external_url` | `link` |
| `author` | `dc:creator`, or else `author` | `author` of the entry, or else of its `source` or of the feed | `authors` of the item, or else its `author`, or else the same two of the feed | `author` |
| `publishedAt` | `pubDate`, or else `dc:date` | `published` | `date_published` | `publishedAt` |
| `updatedAt` | `atom:updated` | `updated` | `date_modified` | `updatedAt` |
| `summary` | `description` | `summary` | `summary` | `summary` |
| `content` | `content:encoded` | `content` | `content_html`, or else `content_text` | `content` |

- **What a feed leaves out is nil.** Mastodon and Bluesky send items without a title, for example, and GitHub's releases have only `updatedAt`. A date that can't be read is nil too, and so is a broken text in a JSON Feed, such as one with a line break that isn't escaped. The rest of the feed is read, unless more than 1,000 values are broken: then `read` throws `brokenJSON`.
- **`id` is always there**, and no two items of a feed have the same one: when two do, only the first stays. For an item without its own, the reader makes one from the link and the date, and the title takes the place of one that is missing. An item with no ID, link or title is left out.
- **`title` and `author`** are text on one line. No HTML formatting is left in a title, or in an author from a script. An author from a feed is as the feed has it. Any of them can still have a `<` in it, so escape them before you put them in HTML.
- **`link` and `website`** are absolute, and always `http` or `https`.
- **`summary` and `content`** are HTML, as the feed sent it or the script printed it. Nothing in it was removed or made safe, so clean it before you show it in a web view. Relative links in it stay relative. Plain text in a JSON Feed becomes HTML: `<` is `&lt;`, and a line break is `<br>`.

The readers don't read RSS 1.0 (`rdf:RDF`). They skip pictures, categories and the sound files of podcasts.

## Use more than one reader

Each reader has its own `Feed` and `FeedItem`, with the same properties. In a file that imports more than one, write the module first, as in `RSSFeed.FeedItem`. To treat their items alike, turn them into a type of your own:

```swift
import AtomFeed
import Foundation
import JSONFeed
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

    init(_ item: JSONFeed.FeedItem) {
        self.init(title: item.title, link: item.link, date: item.publishedAt ?? item.updatedAt)
    }
}

func articles(in data: Data, from address: URL) throws -> [Article] {
    if RSSReader().canRead(data) {
        try RSSReader().read(data, from: address).items.map { Article($0) }
    } else if AtomReader().canRead(data) {
        try AtomReader().read(data, from: address).items.map { Article($0) }
    } else {
        try JSONReader().read(data, from: address).items.map { Article($0) }
    }
}
```

The items of a script become an `Article` in the same way.

## Tests

```sh
swift test
```

This runs the tests of all the readers. If they don't compile because `TestingMacros` isn't found, put `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` in front of `swift test`: the Command Line Tools alone can't build them. The tests don't need the network: their scripts read a made-up website, which the tests serve on your Mac.
