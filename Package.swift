// swift-tools-version: 6.2
import PackageDescription

// SwiftPM reads only the Package.swift at the top of a repository. This one offers the readers, so that an app can add
// them by the repository's URL and import the ones it needs. Each folder has a Package.swift of its own too, to work on
// that reader alone.
let package = Package(
    name: "feed-readers",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "RSSFeed", targets: ["RSSFeed"]),
        .library(name: "AtomFeed", targets: ["AtomFeed"]),
        .library(name: "JSONFeed", targets: ["JSONFeed"]),
        .library(name: "ScriptFeed", targets: ["ScriptFeed"]),
    ],
    // For ScriptFeed only. SwiftPM downloads it for every app, and builds it for those that use ScriptFeed.
    dependencies: [.package(url: "https://github.com/swiftlang/swift-subprocess.git", from: "1.0.3")],
    targets: [
        .target(name: "RSSFeed", path: "RSSFeed/Sources/RSSFeed"),
        .target(name: "AtomFeed", path: "AtomFeed/Sources/AtomFeed"),
        .target(name: "JSONFeed", path: "JSONFeed/Sources/JSONFeed"),
        .target(
            name: "ScriptFeed", dependencies: [.product(name: "Subprocess", package: "swift-subprocess")],
            path: "ScriptFeed/Sources/ScriptFeed"
        ),
        .testTarget(name: "RSSFeedTests", dependencies: ["RSSFeed"], path: "RSSFeed/Tests/RSSFeedTests"),
        .testTarget(name: "AtomFeedTests", dependencies: ["AtomFeed"], path: "AtomFeed/Tests/AtomFeedTests"),
        .testTarget(name: "JSONFeedTests", dependencies: ["JSONFeed"], path: "JSONFeed/Tests/JSONFeedTests"),
        .testTarget(name: "ScriptFeedTests", dependencies: ["ScriptFeed"], path: "ScriptFeed/Tests/ScriptFeedTests"),
    ]
)
