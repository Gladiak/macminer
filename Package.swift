// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MacMiner",
    platforms: [.macOS(.v15)],
    products: [
        .executable(name: "MacMiner", targets: ["MacMiner"]),
    ],
    targets: [
        // Logica di gioco pura (nessuna dipendenza da AppKit/SpriteKit): testabile.
        .target(name: "MacMinerCore"),
        // App menu bar: AppKit + SwiftUI + SpriteKit.
        .executableTarget(name: "MacMiner", dependencies: ["MacMinerCore"]),
        .testTarget(name: "MacMinerCoreTests", dependencies: ["MacMinerCore"]),
    ]
)
