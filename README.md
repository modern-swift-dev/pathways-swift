# Pathways

Pathways is a Swift package for typed deep links. You describe each link as a `Codable` struct with a path pattern. The same type builds the URL and reads it, and a router sends incoming URLs to main-actor handlers. It has no third-party runtime dependencies.

**[Read the documentation](https://modern-swift-dev.github.io/docs/pathways-swift/)** for the guides, the supported values, and the API reference.

## Install

In Xcode, use **File > Add Package Dependencies** and enter `https://github.com/modern-swift-dev/pathways-swift.git`. In a Swift package, add:

```swift title="Package.swift"
dependencies: [
    .package(
        url: "https://github.com/modern-swift-dev/pathways-swift.git",
        from: "2.2.0"
    )
]
```

Then add the product to your target:

```swift title="Package.swift"
.target(
    name: "App",
    dependencies: [
        .product(name: "Pathways", package: "pathways-swift")
    ]
)
```

Pathways needs Swift 6.4 or newer. It supports Linux and iOS 16, macOS 13, tvOS 16, watchOS 9, and visionOS 1 or newer.

## Use

```swift
import Foundation
import Pathways

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

var router = PathwayRouter()
router.register(host: "example.com", ProductRoute.self) { route, query in
    print("Open product \(route.productID), campaign: \(query["campaign"] ?? "none")")
}

let url = URL(string: "https://example.com/products/42?campaign=summer")!
if try !router.handle(url) {
    print("No route for \(url)")
}
```

The [examples](Examples/README.md) are packages that you can run.

## Migrate from 1.x

Pathways 2.0 renames the router to `PathwayRouter`, matches URLs more strictly, and changes the errors. [Migrating to 2.0](https://modern-swift-dev.github.io/docs/pathways-swift/documentation/migrating-to-2/) lists every breaking change.

## Contribute

See [CONTRIBUTING.md](CONTRIBUTING.md). Pathways is available under the [MIT license](LICENSE).
