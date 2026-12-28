// swift-tools-version: 6.4

import PackageDescription

let package = Package(
    name: "RoutingCenterExample",
    platforms: [
        .macOS(.v15)
    ],
    dependencies: [
        // Named, so the package builds from a checkout folder with any name.
        .package(name: "pathways-swift", path: "../..")
    ],
    targets: [
        .executableTarget(
            name: "RoutingCenterExample",
            dependencies: [
                .product(name: "Pathways", package: "pathways-swift")
            ]
        )
    ],
    swiftLanguageModes: [.v6]
)
