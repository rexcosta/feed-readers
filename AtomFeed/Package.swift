// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "AtomFeed",
    platforms: [.macOS(.v14)],
    products: [.library(name: "AtomFeed", targets: ["AtomFeed"])],
    targets: [
        .target(name: "AtomFeed"),
        .testTarget(name: "AtomFeedTests", dependencies: ["AtomFeed"]),
    ]
)
