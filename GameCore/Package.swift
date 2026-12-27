// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GameCore",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GameCore", targets: ["GameCore"]),
    ],
    dependencies: [
        .package(path: "../Shared"),
    ],
    targets: [
        // Engine <-> UI contract (schemaVersion 29); pure Swift, no SwiftUI or SQLite.
        .target(name: "GameCore", dependencies: [.product(name: "Shared", package: "Shared")]),
        .testTarget(name: "GameCoreTests", dependencies: ["GameCore"]),
    ]
)
