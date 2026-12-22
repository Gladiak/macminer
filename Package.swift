// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacMiner",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "MacMiner", targets: ["MacMiner"]),
    ],
    targets: [
        // Pure game logic with no dependency on the macOS UI frameworks.
        .target(name: "MacMinerCore"),
        // Native menu bar app.
        .executableTarget(name: "MacMiner", dependencies: ["MacMinerCore"]),
        .testTarget(name: "MacMinerCoreTests", dependencies: ["MacMinerCore"]),
        .testTarget(name: "MacMinerArtTests", dependencies: ["MacMiner", "MacMinerCore"]),
    ]
)
