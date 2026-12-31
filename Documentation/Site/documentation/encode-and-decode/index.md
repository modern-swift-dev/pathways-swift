---
title: "Encode and decode routes"
description: "Turn a route into a path or a URL, read a URL back into a route, and handle errors."
group: Guides
order: 1
---

# Encode and decode routes

Use `PathwayEncoder` to build a link to share or to send, and `PathwayDecoder` to read one without a router. The samples on this page use these declarations:

```swift
import Foundation
import Pathways

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}
```

## Encode a path

```swift
let path = try PathwayEncoder.shared.encode(ProductRoute(productID: 42))
// /products/42
```

The result is a percent-encoded path that starts with `/`. It has a query when the route has [query fields](/docs/pathways-swift/documentation/query-fields/).

## Encode a URL

Pass a base URL to get a `URL`:

```swift
let base = URL(string: "https://example.com/app/")!
let link = try PathwayEncoder.shared.encode(ProductRoute(productID: 42), relativeTo: base)
print(link.absoluteString) // https://example.com/products/42
```

The encoded path starts with `/`, so it replaces the path of the base URL. In this example, `/app/` is not part of the result. Put such a prefix in the pattern.

## Decode a URL

```swift
let url = URL(string: "https://example.com/products/42")!
let route = try PathwayDecoder.shared.decode(ProductRoute.self, from: url)
// route.productID == 42
```

The decoder differs from the router:

- It always matches the pattern by prefix, so `/products/42/reviews` also decodes. A router can also [match exactly](/docs/pathways-swift/documentation/url-routing/#prefix-and-exact-matching).
- It does not check the host or the scheme. The URL needs a scheme, but it can have no host, as in `myapp:///products/42`.
- It does not read [fragment parameters](/docs/pathways-swift/documentation/request-parameters/).

## Handle errors

The encoder and the decoder throw `PathwayError`. The router throws it too, when it can't decode a route. The cases for a value carry its key and, if there is one, the value:

```swift
do {
    let url = URL(string: "https://example.com/products/abc")!
    _ = try PathwayDecoder.shared.decode(ProductRoute.self, from: url)
} catch PathwayError.notDecodable(let key, let value) {
    print(key ?? "", value ?? "") // productID abc
}
```

| Case | Thrown when |
| --- | --- |
| `notFound(key:)` | A required placeholder or query parameter has no value. |
| `notDecodable(key:value:)` | A value can't be converted, the URL has no scheme, or the type is not a route. |
| `notEncodable(key:value:)` | A value can't be written into the URL. |
| `invalidURL` | The path does not match the pattern. |
| `unsupported` | The model is nested, has an enum with associated values, or has an array outside a query field. |

The encoder does not write a path that would not decode back. It throws `notEncodable` for a placeholder that has an empty value, `.`, `..`, or `nil`.

## A complete program

<!-- include: Examples/CodableRoutes/Sources/CodableRoutesExample/main.swift -->

The [CodableRoutes package](https://github.com/modern-swift-dev/pathways-swift/tree/main/Examples/CodableRoutes) runs with `swift run`.
