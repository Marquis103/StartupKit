// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "StartupKit",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
        .tvOS(.v15),
        .watchOS(.v8)
    ],
    products: [
        .library(
            name: "StartupKit",
            targets: ["StartupKit"]
        ),
    ],
    targets: [
        .target(
            name: "StartupKit"
        ),
        .testTarget(
            name: "StartupKitTests",
            dependencies: ["StartupKit"]
        ),
    ]
)
