---
title: "Documentation | Pathways"
description: "Pathways documentation for typed routes and URL routing."
---

<a id="content"></a>

Documentation

# Work with deep links as Swift values.

Pathways defines flat, typed route models, converts them to and from URLs, and dispatches matching URLs to handlers.

## [Getting started](/docs/pathways-swift/documentation/getting-started/)

Install Pathways, define a route, encode it, decode it, and register a handler.

**[Typed routes](/docs/pathways-swift/documentation/#typed-routes)**

Patterns, coding keys, encoding, decoding, one-way models, and errors.

**[Routing URLs](/docs/pathways-swift/documentation/#routing-urls)**

Typed and path-only handlers, exact hosts, parameters, lifecycle, and SwiftUI integration.

## [Migrating to 2.0](/docs/pathways-swift/documentation/migrating-to-2/)

Every breaking change since 1.1.2: what changed, why, and what to do.

## [Supported values and limits](/docs/pathways-swift/documentation/#supported-values)

Scalar values and the constraints of flat URL path data.

## [Pathways API](/docs/pathways-swift/documentation/pathways/)

The generated reference for the package's single public module.

<a id="typed-routes"></a>

Typed routes

## Patterns follow Codable keys.

Each model declares a static pattern. Literal components identify the route, while components prefixed with `:` bind to Codable keys. Use `CodingKeys` when the Swift property and URL placeholder use different names.

`Pathway` supports encoding and decoding. Use `PathwayEncodable` or `PathwayDecodable` for a one-way model.

<a id="routing-urls"></a>

Routing URLs

## Choose typed or path-only handlers.

Typed handlers validate and decode path values. Path-only handlers use prefix matching when no typed values are needed. A registration can require an exact host, and every handler receives query parameters as `[String: String]`.

`handle(_:)` returns `true` when a handler or the router's `fallback` handled the URL. It returns `false` when nothing matched and when every matching handler declined. It throws when a matching typed route cannot be decoded, and the synchronous form also throws when it selects an asynchronous handler; handlers themselves cannot throw.

<a id="swiftui"></a>

### Route opened URLs in SwiftUI

Where SwiftUI is available, `onOpenURL(routingTo:onError:)` sends each URL opened in a view hierarchy to the router's async `handle(_:)`, so asynchronous handlers run. Routing errors go to `onError` instead of being discarded.

```swift
ContentView()
    .onOpenURL(routingTo: router) { error in
        print("Could not route URL: \(error)")
    }
```

URLs that no registration handles are not errors; set the router's `fallback` to handle them. On macOS, SwiftUI delivers universal links as user activities instead, so [route those as well](https://github.com/modern-swift-dev/pathways-swift#swiftui). The modifier is compiled only where SwiftUI exists, so Linux builds are unaffected.

<a id="supported-values"></a>

Supported values

## Keep route models flat.

Pathways supports strings, booleans, integers (including `Int128` and `UInt128` on the OS versions that have them), floating-point values, raw-value Codable enums, UUIDs, URLs, and ISO 8601 dates. Nested keyed containers, including `Decimal`, and optional path segments are not supported, and arrays are supported only as query fields.

Model fields that are not pattern placeholders map to same-named query parameters: optional ones may be absent, encoding writes them as query items, and array fields collect every repeated item. Fragment parameters are experimental and require an explicit registration option.
