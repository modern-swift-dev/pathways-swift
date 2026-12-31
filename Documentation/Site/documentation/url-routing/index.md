---
title: "URL routing"
description: "How the router admits a URL, matches registrations, and chooses the handler that runs."
group: Learn
order: 2
---

# URL routing

`PathwayRouter` holds your registrations. Each one has a pattern or a path, a handler, and often a host. For each URL that you pass to `handle(_:)`, the router does these steps:

1. It [checks the scheme and the host](/docs/pathways-swift/documentation/hosts-and-schemes/). It rejects a URL that it does not admit.
2. It finds the registrations that match the path.
3. It runs the handler of the most specific one. If that handler [declines](/docs/pathways-swift/documentation/declining-urls/), the next one runs.
4. If no handler handled the URL, it runs the [fallback](/docs/pathways-swift/documentation/fallback/), if there is one.

A router is a value. Registering needs a `var`, and a copy of a router has its own registrations.

## Typed and path registrations

A typed registration decodes a [route](/docs/pathways-swift/documentation/typed-routes/) and passes it to the handler. A [path registration](/docs/pathways-swift/documentation/path-routes/) matches a fixed path and decodes nothing:

```swift
import Foundation
import Pathways

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

var router = PathwayRouter()

router.register(host: "example.com", ProductRoute.self) { route, _ in
    print("Product \(route.productID)")
}

router.register(host: "example.com", path: "/products/featured") { _ in
    print("Featured products")
}

_ = try router.handle(URL(string: "https://example.com/products/featured")!)
// Featured products
```

## Prefix and exact matching

A registration matches by prefix unless you pass `matching: .exact`. This applies to typed and path registrations.

| Registered `/settings` | `.prefix` | `.exact` |
| --- | --- | --- |
| `/settings` | Matches | Matches |
| `/settings/` | Matches | Matches |
| `/settings/privacy` | Matches | No match |
| `/settings-legacy` | No match | No match |

- A prefix matches whole path components only.
- Slashes at either end of a registered path don't matter, and repeated slashes inside it count as one. Repeated slashes in the incoming URL do count, except that two slashes at the start of its path count as one.
- The URL's fragment is ignored, so `/products/42#reviews` matches like `/products/42`. A pattern can name a [fragment route](/docs/pathways-swift/documentation/request-parameters/#match-a-fragment-route).

```swift
router.register(host: "example.com", path: "/", matching: .exact) { _ in
    print("Home")
}
```

Register a home route with `matching: .exact`. With prefix matching, `/` matches every path on its host. Unknown links then open the home screen and never reach the fallback.

## Which registration wins

The order in which you register does not decide, except between equals. The router compares matching registrations like this:

1. At the first path component where two patterns differ, a literal beats a placeholder. So `/products/featured` beats `/products/:productID`.
2. Otherwise, the longer pattern wins.
3. Then exact matching beats prefix matching.
4. Then a registration with a host beats one without.
5. Equally specific registrations keep the first one registered.

## What `handle(_:)` returns

| Result | Meaning |
| --- | --- |
| `true` | A handler or the fallback handled the URL. |
| `false` | The router did not admit the URL, or nothing matched or every match declined and there is no fallback. |
| Throws `PathwayError` | The selected typed route [can't be decoded](/docs/pathways-swift/documentation/encode-and-decode/#handle-errors). The router does not try another registration. |
| Throws `PathwayRouterError` | The synchronous form selected an [asynchronous handler](/docs/pathways-swift/documentation/async-handlers/). |

Handlers can't throw. Report their errors inside the handler.

## A complete program

<!-- include: Examples/RoutingCenter/Sources/RoutingCenterExample/main.swift -->

The [RoutingCenter package](https://github.com/modern-swift-dev/pathways-swift/tree/main/Examples/RoutingCenter) runs with `swift run`.
