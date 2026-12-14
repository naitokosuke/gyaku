// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "gyaku",
    platforms: [.macOS(.v13)],
    products: [
        .executable(name: "gyaku", targets: ["gyaku"]),
    ],
    targets: [
        // Which axes to reverse, and the config. It uses no Apple frameworks,
        // so its tests also run on Linux.
        .target(name: "GyakuCore"),
        // The macOS event tap around the core.
        .executableTarget(
            name: "gyaku",
            dependencies: ["GyakuCore"],
            // The C callback of CoreGraphics is written in the Swift 5 style;
            // the core uses Swift 6 strict concurrency.
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "GyakuCoreTests",
            dependencies: ["GyakuCore"]
        ),
    ]
)
