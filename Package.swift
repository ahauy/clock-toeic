// swift-tools-version: 6.0
import PackageDescription

// Run deterministic business logic tests without an iPhone or an Apple account.
let package = Package(
    name: "ClockTOEIC",
    platforms: [.macOS(.v15)],
    targets: [
        .target(name: "ClockTOEIC", path: "ClockTOEIC",
                exclude: ["App", "Library", "Resources"], sources: ["Bank", "Core"]),
        .testTarget(name: "ClockTOEICTests", dependencies: ["ClockTOEIC"], path: "ClockTOEICTests")
    ]
)
