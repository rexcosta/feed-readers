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
    ],
    targets: [
        .target(name: "RSSFeed", path: "RSSFeed/Sources/RSSFeed"),
        .target(name: "AtomFeed", path: "AtomFeed/Sources/AtomFeed"),
        .testTarget(name: "RSSFeedTests", dependencies: ["RSSFeed"], path: "RSSFeed/Tests/RSSFeedTests"),
        .testTarget(name: "AtomFeedTests", dependencies: ["AtomFeed"], path: "AtomFeed/Tests/AtomFeedTests"),
    ]
)
