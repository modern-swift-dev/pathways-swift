---
title: "Await work in a handler"
description: "Register asynchronous handlers and route URLs with the async form of handle."
group: Guides
order: 10
---

# Await work in a handler

A handler can be `async`, for example to load data or to wait for sign-in before it navigates. Only [request handlers](/docs/pathways-swift/documentation/request-parameters/#read-the-request) can: they receive a `PathwayRequest`, and they return a result.

```swift
import Foundation
import Pathways

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

struct Catalog: Sendable {
    func name(of id: Int) async throws -> String {
        "Product \(id)"
    }
}

let catalog = Catalog()
var router = PathwayRouter()
```

## Register and route

Route URLs with the async `handle(_:)`. It runs synchronous and asynchronous handlers, with the same precedence, [declining](/docs/pathways-swift/documentation/declining-urls/), and [fallback](/docs/pathways-swift/documentation/fallback/). A handler can decline after it has awaited:

```swift
router.register(host: "example.com", ProductRoute.self) { route, _ in
    guard let name = try? await catalog.name(of: route.productID) else {
        return .declined
    }
    print("Show \(name)")
    return .handled
}

@MainActor func open(_ url: URL) async throws -> Bool {
    try await router.handle(url)
}

let handled = try await open(URL(string: "https://example.com/products/42")!)
// handled == true
```

## Synchronous callers

The synchronous `handle(_:)` never skips an asynchronous handler. When it selects one, it throws `PathwayRouterError.asyncHandlerRequiresAsyncHandle`.

In an `async` function or a `Task`, Swift selects the async `handle(_:)`, so write `try await router.handle(url)`.

At the top level of a `main.swift` file, Swift selects the synchronous form, even with `await`. The compiler warns that no `async` operations occur. Call the router from an `async` function, as in the sample above.

In SwiftUI, [the view modifier](/docs/pathways-swift/documentation/swiftui/) uses the async form.
