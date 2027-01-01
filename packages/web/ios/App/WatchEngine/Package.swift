// swift-tools-version: 5.9
import PackageDescription

// The rules and bots of packages/engine, rewritten in Swift because watchOS
// has no web view or JavaScript engine to run the original in. Keep the two in
// step: parity/check.sh plays the same games through both and compares them.
let package = Package(
    name: "TwentyEightEngine",
    platforms: [.watchOS(.v10), .macOS(.v13)],
    products: [.library(name: "TwentyEightEngine", targets: ["TwentyEightEngine"])],
    targets: [
        .target(name: "TwentyEightEngine"),
        .executableTarget(name: "trace", dependencies: ["TwentyEightEngine"]),
    ]
)
