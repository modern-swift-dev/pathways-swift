---
title: "Pathways"
description: "Describe each deep link as a Swift type, then build its URL and route incoming URLs to it."
---

<a id="content"></a>
<a id="urls-that-keep-their-shape"></a>
<a id="latest-release"></a>
<a id="release-heading"></a>
<a id="add-the-package"></a>

An app that opens a link receives a `URL`. It must take the path apart, convert each part to the right type, and decide what to show. Code that does this with strings is easy to get wrong. The code that builds links can also drift away from the code that reads them.

With Pathways, you describe each link as a `Codable` struct with a path pattern. The same type builds the URL and reads it. A router picks the most specific registration for an incoming URL, decodes the struct, and calls your handler on the main actor.

<a id="define-a-typed-route-and-register-its-handler"></a>
<a id="one-model-two-url-operations"></a>

```swift title="Routes.swift"
import Foundation
import Pathways

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

// Build a link.
let path = try PathwayEncoder.shared.encode(ProductRoute(productID: 42))
// /products/42

// Route a link.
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

## When not to use it

- **You have one or two links without values.** A `switch` on `url.path` is enough.
- **Your links have no fixed shape.** A pattern can't have optional path segments, and each placeholder matches exactly one path component.
- **The data is nested.** A route is a flat struct. [Supported values and limits](/docs/pathways-swift/documentation/supported-values/) lists what a field can be.
- **You need a navigation system.** Pathways calls your handler. Your app decides how to show the screen.

## Compared with `onOpenURL` and `URLComponents`

SwiftUI's `onOpenURL` gives you a `URL` and nothing else. You can read it with `URLComponents` and compare strings, or pass it to a router.

| | `URLComponents` and string matching | Pathways |
| --- | --- | --- |
| Choose what runs | You write the conditions, and their order decides | The [most specific registration](/docs/pathways-swift/documentation/url-routing/#which-registration-wins) wins |
| Read values | You convert each string | `Codable` fills a typed struct |
| A value is wrong | You write each check | An [error](/docs/pathways-swift/documentation/encode-and-decode/#handle-errors) names the key and the value |
| Build a link | You write the path a second time | [The same type encodes it](/docs/pathways-swift/documentation/encode-and-decode/) |
| Hosts and schemes | You check them | The router [rejects hosts it does not know](/docs/pathways-swift/documentation/hosts-and-schemes/) |
| Setup | None | A package with no third-party runtime dependencies |

<a id="typed-paths"></a>
<a id="host-aware-routing"></a>
<a id="query-parameters"></a>
<a id="built-for-swift-6"></a>
<a id="built-for-swift-64"></a>
<a id="source-tests-and-releases-stay-together"></a>

## Next steps

- [Get started](/docs/pathways-swift/documentation/getting-started/): add the package and route a first URL.
- [Typed routes](/docs/pathways-swift/documentation/typed-routes/): how a pattern and a struct fit together.
- [URL routing](/docs/pathways-swift/documentation/url-routing/): how the router chooses a handler.
- [Migrating to 2.0](/docs/pathways-swift/documentation/migrating-to-2/): if your app uses Pathways 1.
