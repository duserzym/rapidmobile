// swift-tools-version:5.9
// Test harness for the platform-neutral RAPID Companion code. The app itself is
// built from RAPIDCompanion.xcodeproj; this package compiles the same protocol and
// session sources on macOS so `swift test` can check them against messages
// recorded from the RAPID desktop bridge.
import PackageDescription

let package = Package(
    name: "RapidCompanionCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "RapidCompanionCore", targets: ["RapidCompanionCore"])],
    targets: [
        .target(
            name: "RapidCompanionCore",
            path: "RAPIDCompanion",
            exclude: ["Assets.xcassets", "Info.plist", "RapidCompanionApp.swift", "RapidTheme.swift", "StationDashboard.swift"]
        ),
        .testTarget(
            name: "RapidCompanionCoreTests",
            dependencies: ["RapidCompanionCore"],
            path: "Tests/RapidCompanionCoreTests",
            resources: [.copy("Fixtures")]
        ),
    ]
)
