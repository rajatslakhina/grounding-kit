// swift-tools-version:5.10
import PackageDescription

let package = Package(
    name: "GroundingKit",
    platforms: [
        .macOS(.v13),
        .iOS(.v16),
        .tvOS(.v16),
        .watchOS(.v9)
    ],
    products: [
        .library(name: "GroundingKit", targets: ["GroundingKit"]),
        .executable(name: "GroundingDemo", targets: ["GroundingDemo"])
    ],
    targets: [
        .target(
            name: "GroundingKit",
            swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]
        ),
        .executableTarget(
            name: "GroundingDemo",
            dependencies: ["GroundingKit"],
            swiftSettings: [.enableUpcomingFeature("StrictConcurrency")]
        ),
        .testTarget(
            name: "GroundingKitTests",
            dependencies: ["GroundingKit"]
        )
    ]
)
