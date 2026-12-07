// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Persistence",
    platforms: [.macOS(.v14)],
    products: [.library(name: "Persistence", targets: ["Persistence"])],
    targets: [
        // System SQLite3 only (no package); no SwiftUI. The simulation does not import this.
        .target(name: "Persistence", linkerSettings: [.linkedLibrary("sqlite3")]),
        .testTarget(name: "PersistenceTests", dependencies: ["Persistence"]),
    ]
)
