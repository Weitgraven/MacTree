// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MacTree",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(name: "MacTree", path: "Sources/MacTree"),
        .testTarget(name: "MacTreeTests", dependencies: ["MacTree"], path: "Tests/MacTreeTests"),
    ]
)
