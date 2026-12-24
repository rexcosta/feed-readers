// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "RSSFeed",
    platforms: [.macOS(.v14)],
    products: [.library(name: "RSSFeed", targets: ["RSSFeed"])],
    targets: [
        .target(name: "RSSFeed"),
        .testTarget(name: "RSSFeedTests", dependencies: ["RSSFeed"]),
    ]
)
