# Pathways

Pathways is a small, dependency-free Swift package for defining typed deep-link paths, converting those paths to and from Codable values, and dispatching incoming URLs to main-actor handlers.

```swift
struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

var router = PathwayRouter()
router.register(host: "example.com", ProductRoute.self) { route, query in
    print("Open product \(route.productID)")
    print("Campaign: \(query["campaign"] ?? "none")")
}

let url = URL(string: "https://example.com/products/42?campaign=summer")!
if try !router.handle(url) {
    print("No route for \(url)")
}
```

## Features

- Strongly typed URL path parameters through Swift `Codable`
- Encoding models into percent-escaped URL paths
- Decoding URL paths into application-defined models
- Typed and path-only routing handlers
- Optional exact-host filtering
- Query parameter delivery to handlers
- Experimental fragment-route and fragment-parameter support
- Swift 6 concurrency annotations and main-actor handler execution, with synchronous or `async` handlers
- A SwiftUI modifier that routes opened URLs
- No third-party runtime dependencies

## Requirements

- Swift 6.4 or newer
- macOS 13 or newer
- iOS 16 or newer
- tvOS 16 or newer
- watchOS 9 or newer
- visionOS 1 or newer

## Installation

In Xcode, use **File > Add Package Dependencies** and enter:

```text
https://github.com/modern-swift-dev/pathways-swift.git
```

Or add the package in `Package.swift`:

```swift
dependencies: [
    .package(
        url: "https://github.com/modern-swift-dev/pathways-swift.git",
        from: "2.1.0"
    )
]
```

Add `Pathways` to the target that uses it:

```swift
.target(
    name: "YourTarget",
    dependencies: [
        .product(name: "Pathways", package: "pathways-swift")
    ]
)
```

## Migrating to 2.0

Pathways 2.0 renames the router to `PathwayRouter`, matches URLs more strictly, ranks routes by specificity, reports the failing key and value in errors, and adds request, declining, fallback, and asynchronous handlers. The [Migrating to 2.0 guide](Documentation/Site/documentation/migrating-to-2/index.md) lists every breaking change since 1.1.2 with what changed, why, and what to do. It is also published on the [documentation site](https://modern-swift-dev.github.io/docs/pathways-swift/documentation/migrating-to-2/).

## Quick start

### 1. Define a route

Adopt `Pathway` and declare a path pattern. Placeholder names begin with `:` and correspond to Codable keys.

```swift
import Pathways

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}
```

### 2. Encode and decode

```swift
import Foundation
import Pathways

let path = try PathwayEncoder.shared.encode(ProductRoute(productID: 42))
// /products/42

let url = URL(string: "https://example.com/products/42")!
let route = try PathwayDecoder.shared.decode(ProductRoute.self, from: url)
// route.productID == 42
```

### 3. Register a handler

```swift
var router = PathwayRouter()

router.register(host: "example.com", ProductRoute.self) { route, query in
    navigateToProduct(id: route.productID, campaign: query["campaign"])
}

let handled = try router.handle(url)
```

The handler executes on the main actor. `handle(_:)` returns `true` when a handler or the [fallback](#fallback) handled the URL, and `false` when nothing did. It throws when a matched typed route cannot be decoded. Handlers cannot throw, so report their own errors inside the handler.

## Route patterns

Patterns contain literal path components and named placeholders:

```text
/teams/:teamID/members/:memberID
```

Declare literals unescaped, as in `/my products/:id`; encoding percent-encodes them.

The model stays flat and each placeholder maps to a Codable key:

```swift
struct MemberRoute: Pathway {
    static let pattern = "/teams/:team_id/members/:member_id"

    let teamID: Int
    let memberID: UUID

    enum CodingKeys: String, CodingKey {
        case teamID = "team_id"
        case memberID = "member_id"
    }
}
```

Supported scalar values include strings, booleans, integer types (including `Int128` and `UInt128` on the OS versions that have them), floating-point types, raw-value Codable enums, UUIDs, URLs, and ISO 8601 dates with millisecond precision. Dates outside the years 0000 through 9999 throw when encoded. Decoding rejects a date followed by other text, and a number too large for its type. Nested values are not supported, including `Decimal`, which Foundation encodes as a nested model. Arrays are supported only as query fields.

### Query fields

A field whose coding key is not a pattern placeholder maps to the same-named query parameter. Decoding reads it from the URL's query, and encoding writes it as a query item, so an encoded URL decodes back to an equal model:

```swift
struct SearchRoute: Pathway {
    static let pattern = "/search/:category"

    let category: String
    let page: Int
    let campaign: String?
}

let path = try PathwayEncoder.shared.encode(SearchRoute(category: "books", page: 2, campaign: nil))
// /search/books?page=2

let url = URL(string: "https://example.com/search/books?page=2&campaign=summer")!
let route = try PathwayDecoder.shared.decode(SearchRoute.self, from: url)
// route.page == 2, route.campaign == "summer"
```

Query fields support the same scalar types as placeholders. An optional field may be absent: it decodes as `nil`, and encoding omits it, including when a hand-written `encode(to:)` encodes `nil` explicitly. A missing required field throws `PathwayError.notFound(key:)` naming the key, even when the field's type has a fallback for values it can't decode. Unlike a path component, a query value may be empty, so `?campaign=` decodes as an empty string. A `Bool` field accepts `true` and `false` in any case, `1` and `0`, and a valueless flag: `?debug` and `?debug=` decode as `true`. Encoding writes `true` or `false`. When a name repeats, the last value wins, unless the field is an array: an array field such as `let tag: [String]` collects every `tag` item in URL order, and encoding writes one item per element. A missing array field decodes as empty, or as `nil` when optional, and an empty array writes no items. Arrays cannot fill path placeholders or nest. Typed handlers receive the model with its query fields populated; the query parameters are also still delivered to the handler.

## Path-only routing

Register a path directly when no typed path values are needed:

```swift
router.register(host: "example.com", path: "/settings") { query in
    navigateToSettings(tab: query["tab"])
}
```

Path-only registrations use prefix matching by default, so `/settings` also matches `/settings/privacy`. Prefixes match whole path components, so `/settings` does not match `/settings-legacy`. Pass `matching: .exact` when the complete normalized path must match:

```swift
router.register(host: "example.com", path: "/settings", matching: .exact) { query in
    navigateToSettings(tab: query["tab"])
}
```

Register a home route with `matching: .exact`. With prefix matching, `/` matches every path on its host, so unknown links open the home screen and never reach the [fallback](#fallback).

Exact matching also applies to typed routes. With either policy, each `:` placeholder matches exactly one non-empty path component.

When several registrations match a URL, the most specific one runs. At the first path component where two patterns differ, a literal beats a `:` placeholder, so `/products/featured` wins over `/products/:productID`. Otherwise the longer pattern wins, then exact matching beats prefix matching, then a host-specific registration beats a hostless one. Equally specific registrations keep the first one registered. When the selected handler declines the URL, routing falls through to the next registration in that order.

## Removing routes

Every registration returns a discardable `PathwayRegistrationID`. Pass it to `unregister(_:)` to remove just that registration, such as when a feature or screen goes away; `reset()` removes every registration:

```swift
let registration = router.register(host: "example.com", path: "/promotions") { _ in
    showPromotions()
}

router.unregister(registration)
```

Other registrations, including those for the same pattern, stay registered. Removing the last registration for a host also stops the router from [admitting that host](#hosts-and-schemes), so hostless registrations and the fallback no longer receive its URLs unless it is the `baseHost`. Unregistering an unknown or already-removed identifier does nothing.

## Hosts and schemes

Before it looks for a matching route, the router decides whether to admit a URL, based on its host:

| URL | Admitted when | Can reach |
| --- | --- | --- |
| Has a host | The host equals `baseHost` or one declared by a registration | That host's registrations, hostless registrations, the fallback |
| Has no host, such as `myapp:///products/42` | `baseHost` is empty, the default | Hostless registrations, the fallback |

The URL also needs a scheme that `allowedSchemes` accepts. For a URL that isn't admitted, `handle(_:)` returns `false`, and not even the [fallback](#fallback) runs.

A registration without a host therefore handles web links only for hosts the router knows. Set `baseHost` to name one:

```swift
router.baseHost = "example.com"

router.register(ProductRoute.self) { route, _ in
    navigateToProduct(id: route.productID)
}
```

Setting `baseHost` stops URLs without a host from routing. To handle both `https://example.com/products/42` and `myapp:///products/42`, leave `baseHost` empty and register at least one route with `host: "example.com"`, which admits that host for the hostless registrations too.

Hosts are compared case-insensitively, against the form that `URL.host` reports. Register a host without its port, so `localhost` rather than `localhost:8080`. Register an internationalized host in its ASCII form, so `xn--mnchen-3ya.de` rather than `münchen.de`: Foundation reports that form for both spellings. The exception is a URL that percent-encodes the host, as in `https://m%C3%BCnchen.de`, for which it reports `münchen.de`. Register that spelling as well if you expect such URLs.

Every scheme is accepted by default; restrict it when the same path must not be reachable through another scheme:

```swift
router.allowedSchemes = ["https"]
```

### Custom-scheme URLs

Custom-scheme deep links come in two shapes, and each needs its own registration:

- `myapp://products/42` has a host. Foundation parses `products` as the host and `/42` as the path, so register for that host with a pattern that starts after it:

  ```swift
  struct ProductIDRoute: Pathway {
      static let pattern = "/:productID"

      let productID: Int
  }

  router.register(host: "products", ProductIDRoute.self) { route, _ in
      navigateToProduct(id: route.productID)
  }
  ```

- `myapp:///products/42` has no host, and its whole path is `/products/42`. A URL without a host only reaches hostless registrations, and only while `baseHost` is empty (the default):

  ```swift
  router.register(ProductRoute.self) { route, _ in
      navigateToProduct(id: route.productID)
  }
  ```

Host-specific registrations never match a URL without a host, and `allowedSchemes` applies to both shapes.

## Query and fragment parameters

Handler dictionaries contain standard query parameters by default. For URLs that encode a route and parameters in the fragment, opt in per registration:

```swift
router.register(
    host: "example.com",
    path: "/callback/#complete",
    supportFragmentParams: true
) { parameters in
    completeSignIn(token: parameters["token"])
}
```

This supports a URL such as `https://example.com/callback#complete?token=abc`. A typed registration that opts in also decodes its query fields from fragment parameters, which win over standard parameters of the same name. Fragment handling is experimental.

Only parameters after a `?` in the fragment are delivered. Sign-in services that redirect to a URL such as `https://example.com/callback#access_token=abc` put them directly in the fragment, so read it from the request's URL:

```swift
router.register(host: "example.com", path: "/callback") { request in
    let fragment = URLComponents(url: request.url, resolvingAgainstBaseURL: true)?.percentEncodedFragment
    var parameters = URLComponents()
    parameters.percentEncodedQuery = fragment
    guard let token = parameters.queryItems?.first(where: { $0.name == "access_token" })?.value else {
        return .declined
    }
    completeSignIn(token: token)
    return .handled
}
```

Encoding a route whose pattern names a fragment writes its query fields before the `#`, as in `/callback/?token=abc#complete`. That URL decodes with or without `supportFragmentParams`.

A fragment takes part in matching only when the pattern names one, as `/callback/#complete` does. The URL's fragment must then start where the pattern's does: `/callback/%23complete` has no fragment, so it doesn't match. When the pattern names no fragment, the URL's is ignored, so `/products/42#reviews` matches like `/products/42`.

A parameter without a value, such as `?debug`, is delivered as an empty string. When a name repeats, the last value wins. A `+` stays a literal plus sign, so percent-encode spaces as `%20`.

### Request handlers

A handler can receive a `PathwayRequest` instead of the parameter dictionary. The request carries the original URL, the same `parameters` dictionary, and the ordered `queryItems`, which keep every value of a repeated name and leave valueless flags with a `nil` value. A request handler returns whether it handled the URL:

```swift
router.register(host: "example.com", ProductRoute.self) { route, request in
    analytics.log(opened: request.url)
    let tags = request.queryItems.filter { $0.name == "tag" }.compactMap(\.value)
    navigateToProduct(id: route.productID, tags: tags)
    return .handled
}

router.register(host: "example.com", path: "/search") { request in
    search(terms: request.queryItems.filter { $0.name == "q" }.compactMap(\.value))
    return .handled
}
```

When fragment parameters are enabled for the registration, the fragment's query items follow the standard ones.

To unit test a request handler, create the request it would receive with `PathwayRequest(url:)`.

### Declining a URL

A request handler can decide at runtime that it cannot handle a URL, for example while a feature flag is off. Return `.declined` and the router tries the next most specific matching registration; return `.handled` to stop:

```swift
router.register(host: "example.com", path: "/checkout") { request in
    guard features.isCheckoutEnabled else {
        return .declined
    }
    openCheckout(request.url)
    return .handled
}
```

`handle(_:)` returns `false` when every matching handler declines and there is no fallback. Handlers that receive the parameter dictionary don't return a result and always count as handled. Declining is the handler's choice only: a typed route that fails to decode still throws.

Write `return` when the handler only calls a function that returns a `PathwayHandlerResult`. Without it, Swift picks the parameter-dictionary form, which ignores the result, so a `.declined` is lost. The compiler warns that the result of the call is unused:

```swift
// Always counts as handled.
router.register(host: "example.com", ProductRoute.self) { route, _ in open(route) }

// Declines when open(_:) does.
router.register(host: "example.com", ProductRoute.self) { route, _ in return open(route) }
```

Annotating the closure's result, as in `{ route, _ -> PathwayHandlerResult in open(route) }`, works too.

### Fallback

Give the router one place to handle links it could not route, such as showing a generic screen or opening the URL in a browser:

```swift
router.allowedSchemes = ["https"]
router.fallback = { request in
    openInBrowser(request.url)
}
```

Restrict `allowedSchemes` before you open a URL elsewhere. While `baseHost` is empty, the fallback also receives URLs without a host, whatever their scheme, including `mailto:`, `javascript:`, and `file:` URLs.

The fallback runs when no registration matches the URL or every matching handler declines, and `handle(_:)` then returns `true`. It does not run for URLs that the router [doesn't admit](#hosts-and-schemes), so `handle(_:)` still returns `false` for those, nor after a decode error, which still throws.

### Asynchronous handlers

A request handler that needs to await, for example to load data or wait for authentication, can be `async`. It can also decline based on that work. Route URLs with the async `handle(_:)`, which runs synchronous and asynchronous handlers with the same precedence, fall-through, and fallback:

```swift
router.register(host: "example.com", ProductRoute.self) { route, _ in
    guard let product = try? await catalog.product(id: route.productID) else {
        return .declined
    }
    show(product)
    return .handled
}

let handled = try await router.handle(url)
```

The synchronous `handle(_:)` never skips an asynchronous handler: when it selects one, it throws `PathwayRouterError.asyncHandlerRequiresAsyncHandle`. In an `async` context, Swift selects the async `handle(_:)`, so write `try await router.handle(url)`.

## SwiftUI

Where SwiftUI is available, route URLs opened in a view hierarchy with `onOpenURL(routingTo:onError:)`. It passes each URL to the router's async `handle(_:)`, so asynchronous handlers run, and reports routing errors to `onError` instead of discarding them:

```swift
@main
struct ShopApp: App {
    let router: PathwayRouter = {
        var router = PathwayRouter()
        router.register(host: "example.com", ProductRoute.self) { route, _ in
            navigateToProduct(id: route.productID)
        }
        return router
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL(routingTo: router) { error in
                    print("Could not route URL: \(error)")
                }
        }
    }
}
```

URLs that no registration handles are not errors; set the router's `fallback` to handle them.

Each URL is routed in its own task. When two links open in quick succession, a slow asynchronous handler for the first can finish after the second one's. If that would leave the wrong screen open, check after awaiting that the link is still the latest one before you navigate.

On macOS, SwiftUI delivers universal links as user activities, which the modifier doesn't receive. Route them as well:

```swift
ContentView()
    .onOpenURL(routingTo: router) { error in
        print("Could not route URL: \(error)")
    }
    #if os(macOS)
    .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
        guard let url = activity.webpageURL else {
            return
        }
        Task {
            do {
                _ = try await router.handle(url)
            } catch {
                print("Could not route URL: \(error)")
            }
        }
    }
    #endif
```

The modifier is compiled only where SwiftUI exists, so Linux builds are unaffected.

## Examples

The [Examples](Examples/README.md) directory contains standalone packages:

- [CodableRoutes](Examples/CodableRoutes/README.md) demonstrates model encoding and decoding.
- [RoutingCenter](Examples/RoutingCenter/README.md) demonstrates host-aware dispatch and query parameters.

Each can be run independently with `swift run` from its directory.

## Documentation

- [Guide](https://modern-swift-dev.github.io/docs/pathways-swift/)
- [Migrating to 2.0](https://modern-swift-dev.github.io/docs/pathways-swift/documentation/migrating-to-2/)
- [Examples](https://modern-swift-dev.github.io/docs/pathways-swift/examples/)
- [API documentation](https://modern-swift-dev.github.io/docs/pathways-swift/documentation/pathways/)

## Contributing

Guides and examples live in [Documentation/Site](Documentation/Site). The [central documentation repository](https://github.com/modern-swift-dev/docs) owns the shared Astro theme, builds the guides and DocC API reference, and publishes them daily. For local builds and previews, follow the [docs README](https://github.com/modern-swift-dev/docs/blob/main/README.md).

See [CONTRIBUTING.md](CONTRIBUTING.md) for development and maintenance instructions.

## License

Pathways is available under the MIT License. See [LICENSE](LICENSE).
