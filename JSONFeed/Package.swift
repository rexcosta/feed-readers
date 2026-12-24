// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "JSONFeed",
    platforms: [.macOS(.v14)],
    products: [.library(name: "JSONFeed", targets: ["JSONFeed"])],
    targets: [
        .target(name: "JSONFeed"),
        .testTarget(name: "JSONFeedTests", dependencies: ["JSONFeed"]),
    ]
)
