# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

The repository has four Swift packages, each in a folder of its own:

- **`RSSFeed/`**: `RSSReader`, which reads RSS feeds.
- **`AtomFeed/`**: `AtomReader`, which reads Atom feeds.
- **`JSONFeed/`**: `JSONReader`, which reads JSON Feeds.
- **`ScriptFeed/`**: `ScriptReader`, which runs a bash script for a website without a feed, and reads the items that it prints.

## Commands

Use Xcode's toolchain for every build and test. `xcode-select` points at the Command Line Tools, where SwiftPM can't find Swift Testing's `TestingMacros` plugin, so the test targets don't compile there. That failure is not a code bug.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift build --build-tests                                    # all readers, tests included
swift test                                                   # all tests
swift test --filter AtomFeedTests                            # one reader
swift test --filter RSSFeedTests.ItemTests                   # one suite
swift test --filter 'RSSFeedTests.ItemTests/blankTextIsNil'  # one test
```

These run in the top folder. In the folder of a reader, they do the same for that reader alone. Some suites, such as `DateTests`, are in more than one package, so start a filter with the test target.

## How the repository is put together

- **`Package.swift` at the top** offers all products, so that an app can choose. It is the only one SwiftPM reads when an app adds the repository by its URL. Its targets point into the folders. Each folder also has a `Package.swift` of its own, to work on that reader alone. A change to a target or a platform goes in both.
- **No shared code**, on purpose: each reader stands on its own. So each has its own `Feed`, `FeedItem` and `FeedError`, and `Feed.swift` is the same file in all of them. `PlainText.swift` is the same file in `RSSFeed`, `JSONFeed` and `ScriptFeed`, and `DateReader.swift` in `RSSFeed` and `ScriptFeed`. Change the copies together. This prints nothing when they are the same:

  ```sh
  for reader in AtomFeed JSONFeed ScriptFeed; do cmp RSSFeed/Sources/RSSFeed/Feed.swift $reader/Sources/$reader/Feed.swift; done
  for reader in JSONFeed ScriptFeed; do cmp RSSFeed/Sources/RSSFeed/PlainText.swift $reader/Sources/$reader/PlainText.swift; done
  cmp RSSFeed/Sources/RSSFeed/DateReader.swift ScriptFeed/Sources/ScriptFeed/DateReader.swift
  ```

- **The same API.** `RSSReader`, `AtomReader` and `JSONReader` have the same two methods, `canRead` and `read`, and follow the same rules for IDs, titles, links and dates. A fix in one may belong in the others too. `ScriptReader` follows these rules, but has no `canRead`, and its `read` is async and throws a `ScriptError`. `FeedError` is in `ScriptFeed` only because `Feed.swift` is the same file everywhere.
- **A new reader** gets a folder of the same shape, with a copy of `Feed.swift`, a product and two targets in the `Package.swift` at the top, and its place in `README.md`.

### Inside each reader

- **`RSSFeed`**: `RSSParser` goes through the XML and gathers the texts of the channel and of each item. `Rules.swift` makes a `FeedItem` of these texts, and says which element comes first. `DateReader.swift` and `PlainText.swift` read the dates and the titles.
- **`AtomFeed`**: `FeedXML` reads the XML into a tree of `Element`, and `AtomReader.swift` makes a `FeedItem` of each entry in it. `Links.swift` finds the web page, `HTML.swift` reads a title, a summary or a content by its `type`, and `Dates.swift` and `PlainText.swift` read the dates and the titles.
- **`JSONFeed`**: `JSONReader.swift` says which data is a JSON Feed, and on which line broken JSON has its error. `FeedJSON.swift` reads each value of the JSON on its own. `Rules.swift` makes a `FeedItem` of each item, and says which key comes first. `HTML.swift` makes HTML of plain text, and `Dates.swift` and `PlainText.swift` read the dates and the titles.
- **`ScriptFeed`**: `ScriptReader` runs `/bin/bash` with the script and the address, and says what went wrong as a `ScriptError`. `Turns.swift` lets only 8 scripts run at the same time. `CommandRunner.swift` starts the script with swift-subprocess, reads what it prints and stops it. It comes from `firebase-wrapper`, so a fix in one may belong in the other. `Rules.swift` makes a `FeedItem` of each line. The tests run real scripts. `Site.swift` is a made-up website on this Mac, and `SiteTests` takes the two bash scripts out of `README.md` and runs them on it.

### What feeds, `XMLParser` and `JSONDecoder` do that isn't obvious

- `XMLParser` fails when there is blank space before the XML declaration. `RSSFeed` and `AtomFeed` skip it, and count its lines for `brokenXML`.
- After an error, `XMLParser` goes on to the last line. The line of the error is right only in `parser(_:parseErrorOccurred:)`.
- A long text comes in many pieces. `FeedXML` keeps them apart and joins them only when the text is read, because joining each one to the last would copy the text every time.
- `XMLParser` has no limit for elements in each other. `FeedXML` keeps 100 levels, because writing them as HTML calls itself for each one.
- `JSONDecoder` goes through the structure first, and reads a text only when it is asked for. So a text with a raw line break, half an emoji or a byte that isn't UTF-8 loses only itself. A key like that loses its whole object. Apple doesn't promise this. The test `aBrokenTextLosesOnlyItself` notices when it changes.
- For each broken value, `JSONDecoder` goes through the data from the start, to say where it is. 20,000 of them in 0.5 MB took 2.5 seconds, and twice as many take four times as long. So `BrokenValues` counts them, and with more than 1,000 `read` throws `brokenJSON`.
- An error in the structure of the JSON is `DecodingError.dataCorrupted`. The number of bytes before it is in the `userInfo` of its `underlyingError`, under `"NSJSONSerializationErrorIndex"`. It doesn't count a byte order mark, and it is missing when the data ends too early.
- The `version` of a JSON Feed can be its last key, so `canRead` goes through all of the JSON.
- The standard of JSON Feed wants plain text in titles and summaries, but some feeds have entities or HTML there.
- Nothing in RSS says whether a title is text or HTML. `RSSFeed` removes only the tags that people use in a title, so `Array<Element>` stays.
- Feeds leave things out: Mastodon and Bluesky have no titles, Hacker News has no IDs, and the Swift blog and GitHub's releases have only `updated`.

### What scripts do that isn't obvious

- An app that was opened from the Finder has a `PATH` without Homebrew's folders, and no language. `ScriptReader` adds both. On macOS 14, `jq` comes from Homebrew. Without a language, bash and `cut -c` cut an "é" in half.
- Such an app can have only 256 files open, and a script needs up to 7 of them. When swift-subprocess can't open its first ones, no script runs until the app quits. `ulimit -n 256` gives a program in Terminal the same limit.
- A script can close its outputs and go on, and it can end and leave programs behind. So `CommandRunner` waits until the script itself has ended, and then stops what it left.
- In an app with the App Sandbox, bash can't make its temporary files for `<<` and `<<<`, wherever `TMPDIR` points. So the script in `README.md` uses a pipe.
- `jq` leaves the character U+2028 in a text as it is, and Swift's `isNewline` would split the line there. So only a line feed ends a line.
- `JSONDecoder` refuses a line with half a character in it, which `cut -c` can leave. `String(decoding:as:)` turns it into "�" first.
- Both outputs of a script are read in one task group. With `async let`, a script that writes errors without end is noticed only when its time is up.
- `jq` without `-c` prints an item over several lines. None of them is an item, so `read` throws `wrongFormat`, and not a feed without items.
- A loop with `echo` takes seconds to print 10 MB on a busy Mac, and so does `tr`. The tests use `yes` and `cat`.

## Rules

- One odd item never makes a feed unreadable: what can't be read is nil. Only an error in the XML does, such as `&nbsp;` outside CDATA, or one in the structure of the JSON, such as a quote that isn't escaped, or more than 1,000 broken values in it: `read` then throws `brokenXML` or `brokenJSON`. A script that fails gives no items either, also not those it printed before: half a list looks like a whole one.
- A feed never makes an app load or open anything by itself. External entities stay off, only `http` and `https` links are kept, and `NSAttributedString` never reads the HTML, because it can load things from the network.
- Dates are read the same way on every Mac: with the Gregorian calendar and GMT, never with the settings of the Mac.
- Foundation only, no other packages. The one exception is `ScriptFeed`, which starts scripts with swift-subprocess. Its tests also use Network, for the made-up website.
- Test feeds, scripts and pages are short and made up. No copies of real articles, and no network.
- Keep `README.md` in step with changes to public behavior.
- The docs use short, plain sentences that say what a thing does and why. Write new ones the same way.

## Docs

Designs and plans go in `docs/superpowers/`. That folder and `.superpowers/` are local: `.gitignore` keeps them out of the repository.

## PRs

- Do not use `git push` for the `main` branch. Make each change in a branch, and send the branch as a PR.
- Before you make a PR, use the `pr-description` agent. Tell the agent the branch, its base branch, and which checks you did.
- Show the title and the body from the agent to the user before you make the PR.
- Do not merge a PR. The user merges the PRs.
