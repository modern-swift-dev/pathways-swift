---
title: "Getting started"
description: "Add Pathways to your app, define a typed route, and route a first URL."
group: Start
---

<a id="content"></a>

# Getting started

<a id="requirements"></a>

Add the package, define a route, and route a URL to it.

## Add the package

In Xcode, choose File > Add Package Dependencies and enter `https://github.com/modern-swift-dev/pathways-swift.git`.

For a Swift package, add it to the dependencies in `Package.swift`:

```swift title="Package.swift"
.package(
    url: "https://github.com/modern-swift-dev/pathways-swift.git",
    from: "{{version}}"
)
```

Then add the `Pathways` product to the target that uses it:

```swift title="Package.swift"
.target(
    name: "App",
    dependencies: [
        .product(name: "Pathways", package: "pathways-swift")
    ]
)
```

## Define a typed route

A route is a struct that adopts `Pathway` and has a static `pattern`. A part of the pattern that starts with `:` is a placeholder. Its name is the coding key of a property.

```swift
import Foundation
import Pathways

struct ProfileRoute: Pathway {
    static let pattern = "/profiles/:userID"

    let userID: Int
}
```

## Route incoming URLs

Create a router and register a handler for the route. Then pass each incoming URL to `handle(_:)` on the main actor.

```swift
var router = PathwayRouter()

router.register(host: "example.com", ProfileRoute.self) { route, query in
    print("Open profile \(route.userID)")
    print("Source: \(query["source"] ?? "unknown")")
}

let url = URL(string: "https://example.com/profiles/42?source=mail")!
let handled = try router.handle(url)
```

The router matches the URL, decodes a `ProfileRoute`, and calls the handler with it and with the query parameters. In a SwiftUI app, [a view modifier passes opened URLs to the router](/docs/pathways-swift/documentation/swiftui/).

<a id="compare-the-result"></a>

## Check the result

`handle(_:)` returns `true` when a handler or the router's [fallback](/docs/pathways-swift/documentation/fallback/) handled the URL, and `false` when nothing did. It throws when the URL matches a typed route but a value can't be decoded:

```swift
do {
    if try !router.handle(URL(string: "https://example.com/unknown")!) {
        print("No route")
    }
    _ = try router.handle(URL(string: "https://example.com/profiles/abc")!)
} catch {
    print(error) // Cannot decode key "userID" from "abc".
}
```

<a id="encode-and-decode-the-route"></a>

## Next steps

- [Encode and decode routes](/docs/pathways-swift/documentation/encode-and-decode/): build links with the same type.
- [Typed routes](/docs/pathways-swift/documentation/typed-routes/): patterns and coding keys.
- [URL routing](/docs/pathways-swift/documentation/url-routing/): how the router chooses a handler.
