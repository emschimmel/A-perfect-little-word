// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "App",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(path: "../GameCore"),
        .package(path: "../Persistence"),
        .package(path: "../Shared"),
    ],
    targets: [
        .executableTarget(
            name: "APerfectLittleWorld",
            dependencies: [
                .product(name: "GameCore", package: "GameCore"),
                .product(name: "Persistence", package: "Persistence"),
                .product(name: "Shared", package: "Shared"),
            ],
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "APerfectLittleWorldTests",
            dependencies: [
                "APerfectLittleWorld",
                .product(name: "GameCore", package: "GameCore"),
                .product(name: "Persistence", package: "Persistence")
            ],
            path: "Tests/APerfectLittleWorldTests"
        ),
    ]
)
