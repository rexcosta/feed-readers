// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ScriptFeed",
    platforms: [.macOS(.v14)],
    products: [.library(name: "ScriptFeed", targets: ["ScriptFeed"])],
    dependencies: [.package(url: "https://github.com/swiftlang/swift-subprocess.git", from: "1.0.3")],
    targets: [
        .target(name: "ScriptFeed", dependencies: [.product(name: "Subprocess", package: "swift-subprocess")]),
        .testTarget(name: "ScriptFeedTests", dependencies: ["ScriptFeed"]),
    ]
)
