// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Shared",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "Shared", targets: ["Shared"]),
    ],
    dependencies: [
        .package(url: "https://github.com/jpsim/Yams.git", from: "5.1.0"),
    ],
    targets: [
        .target(name: "Shared", dependencies: ["Yams"], resources: [.process("Resources/game-config.yml"), .copy("Resources/rules")]),
        .testTarget(name: "SharedTests", dependencies: ["Shared"]),
    ]
)
