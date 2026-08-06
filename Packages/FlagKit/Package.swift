// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlagKit",
    platforms: [
        .iOS(.v17),
        // macOS is supported so `swift test` runs natively (no simulator) in CI.
        .macOS(.v14)
    ],
    products: [
        // The public SDK product the sample app (and any host app) links against.
        .library(
            name: "FlagKit",
            targets: ["FlagKit"]
        )
    ],
    targets: [
        .target(
            name: "FlagKit",
            resources: [
                // Bundled remote-config payload backing the fake service.
                .process("Resources")
            ],
            swiftSettings: [
                // Strict concurrency is on by default in the Swift 6 language mode.
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "FlagKitTests",
            dependencies: ["FlagKit"],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
