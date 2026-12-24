// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "PathwaysBenchmarks",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(path: "..")
    ],
    targets: [
        .executableTarget(
            name: "PathwaysBenchmarks",
            dependencies: [
                .product(name: "Pathways", package: "pathways-swift")
            ]
        )
    ],
    swiftLanguageModes: [.v6]
)
