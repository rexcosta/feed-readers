# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

The repository has two Swift packages, each in a folder of its own:

- **`RSSFeed/`**: `RSSReader`, which reads RSS feeds.
- **`AtomFeed/`**: `AtomReader`, which reads Atom feeds.

## Commands

Use Xcode's toolchain for every build and test. `xcode-select` points at the Command Line Tools, where SwiftPM can't find Swift Testing's `TestingMacros` plugin, so the test targets don't compile there. That failure is not a code bug.

```sh
export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
swift build --build-tests                                    # both readers, tests included
swift test                                                   # all tests
swift test --filter AtomFeedTests                            # one reader
swift test --filter RSSFeedTests.ItemTests                   # one suite
swift test --filter 'RSSFeedTests.ItemTests/blankTextIsNil'  # one test
```

These run in the top folder. In the folder of a reader, they do the same for that reader alone. Some suites, such as `DateTests`, are in both packages, so start a filter with the test target.

## How the repository is put together

- **`Package.swift` at the top** offers both products, so that an app can choose. It is the only one SwiftPM reads when an app adds the repository by its URL. Its targets point into the two folders. Each folder also has a `Package.swift` of its own, to work on that reader alone. A change to a target or a platform goes in both.
- **No shared code**, on purpose: each reader stands on its own. So each has its own `Feed`, `FeedItem` and `FeedError`, and `Feed.swift` is the same file in both. Change the two together. `cmp RSSFeed/Sources/RSSFeed/Feed.swift AtomFeed/Sources/AtomFeed/Feed.swift` prints nothing when they are the same.
- **The same API.** `RSSReader` and `AtomReader` have the same two methods, `canRead` and `read`, and follow the same rules for IDs, titles, links and dates. A fix in one may belong in the other too.
- **A new reader** gets a folder of the same shape, with a copy of `Feed.swift`, a product and two targets in the `Package.swift` at the top, and its place in `README.md`.

### Inside each reader

- **`RSSFeed`**: `RSSParser` goes through the XML and gathers the texts of the channel and of each item. `Rules.swift` makes a `FeedItem` of these texts, and says which element comes first. `DateReader.swift` and `PlainText.swift` read the dates and the titles.
- **`AtomFeed`**: `FeedXML` reads the XML into a tree of `Element`, and `AtomReader.swift` makes a `FeedItem` of each entry in it. `Links.swift` finds the web page, `HTML.swift` reads a title, a summary or a content by its `type`, and `Dates.swift` and `PlainText.swift` read the dates and the titles.

### What feeds and `XMLParser` do that isn't obvious

- `XMLParser` fails when there is blank space before the XML declaration. Both readers skip it, and count its lines for `brokenXML`.
- After an error, `XMLParser` goes on to the last line. The line of the error is right only in `parser(_:parseErrorOccurred:)`.
- A long text comes in many pieces. `FeedXML` keeps them apart and joins them only when the text is read, because joining each one to the last would copy the text every time.
- `XMLParser` has no limit for elements in each other. `FeedXML` keeps 100 levels, because writing them as HTML calls itself for each one.
- Nothing in RSS says whether a title is text or HTML. `RSSFeed` removes only the tags that people use in a title, so `Array<Element>` stays.
- Feeds leave things out: Mastodon and Bluesky have no titles, Hacker News has no IDs, and the Swift blog and GitHub's releases have only `updated`.

## Rules

- One odd item never makes a feed unreadable: what can't be read is nil. Only an error in the XML does, such as `&nbsp;` outside CDATA: `read` then throws `brokenXML`.
- A feed never makes an app load or open anything by itself. External entities stay off, only `http` and `https` links are kept, and `NSAttributedString` never reads the HTML, because it can load things from the network.
- Dates are read the same way on every Mac: with the Gregorian calendar and GMT, never with the settings of the Mac.
- Foundation only, no other packages.
- Test feeds are short and made up. No copies of real articles, and no network.
- Keep `README.md` in step with changes to public behavior.
- The docs use short, plain sentences that say what a thing does and why. Write new ones the same way.

## Docs

Designs and plans go in `docs/superpowers/`. That folder and `.superpowers/` are local: `.gitignore` keeps them out of the repository.

## PRs

- Do not use `git push` for the `main` branch. Make each change in a branch, and send the branch as a PR.
- Before you make a PR, use the `pr-description` agent. Tell the agent the branch, its base branch, and which checks you did.
- Show the title and the body from the agent to the user before you make the PR.
- Do not merge a PR. The user merges the PRs.
