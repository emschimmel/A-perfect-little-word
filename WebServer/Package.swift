// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "APerfectLittleWorldWebServer",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "APerfectLittleWorldWebServer", targets: ["APerfectLittleWorldWebServer"])
    ],
    dependencies: [
        .package(path: "../GameCore"),
        .package(path: "../Persistence")
    ],
    targets: [
        .executableTarget(
            name: "APerfectLittleWorldWebServer",
            dependencies: [
                .product(name: "GameCore", package: "GameCore"),
                .product(name: "Persistence", package: "Persistence")
            ]
        ),
        .testTarget(
            name: "APerfectLittleWorldWebServerTests",
            dependencies: [
                "APerfectLittleWorldWebServer",
                .product(name: "GameCore", package: "GameCore"),
                .product(name: "Persistence", package: "Persistence")
            ]
        )
    ]
)
