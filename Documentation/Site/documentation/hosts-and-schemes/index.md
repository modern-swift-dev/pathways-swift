---
title: "Choose hosts and schemes"
description: "Control which URLs the router admits, by host and by scheme."
group: Guides
order: 6
---

# Choose hosts and schemes

Before the router looks for a route, it decides whether to admit the URL. Set this up so that your routes receive the links that you expect, and no others.

| URL | Admitted when | Can reach |
| --- | --- | --- |
| Has a host | The host equals `baseHost`, or a registration declares it | The registrations for that host, registrations without a host, the fallback |
| Has no host, such as `myapp:///products/42` | `baseHost` is empty, the default | Registrations without a host, the fallback |

The URL also needs a scheme that `allowedSchemes` accepts. A URL without a scheme, such as `//example.com/a`, is never admitted. For a URL that is not admitted, `handle(_:)` returns `false`, and the [fallback](/docs/pathways-swift/documentation/fallback/) does not run.

The samples on this page use these declarations:

```swift
import Foundation
import Pathways

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

var router = PathwayRouter()
```

## Name the host of your web links

A registration without a host handles web links only for hosts that the router knows. Set `baseHost` to name one:

```swift
router.baseHost = "example.com"

router.register(ProductRoute.self) { route, _ in
    print("Product \(route.productID)")
}

_ = try router.handle(URL(string: "https://example.com/products/42")!)
```

You can also give the host to each registration, with `register(host:_:)`.

## Route web links without a host

Setting `baseHost` stops URLs without a host. To handle both `https://example.com/products/42` and `myapp:///products/42`, leave `baseHost` empty and register at least one route with `host: "example.com"`. This also admits that host for registrations without a host:

<!-- separate example -->

```swift
import Foundation
import Pathways

var router = PathwayRouter()

router.register(path: "/products") { _ in
    print("Products")
}
router.register(host: "example.com", path: "/terms") { _ in
    print("Terms")
}

_ = try router.handle(URL(string: "https://example.com/products")!) // Products
_ = try router.handle(URL(string: "myapp:///products")!)           // Products
```

## Write a host

The router compares hosts without regard to case, against the form that `URL.host` reports.

- Leave out the port: `localhost`, not `localhost:8080`.
- Write an internationalized host in its ASCII form: `xn--mnchen-3ya.de`, not `münchen.de`. Foundation reports this form for both spellings.
- A URL that percent-encodes the host, as in `https://m%C3%BCnchen.de`, reports `münchen.de`. Register that spelling too if you expect such URLs.

The router rejects a URL whose host has percent escapes that are not valid UTF-8.

## Restrict the schemes

The router accepts every scheme by default. Restrict it when a path must not be reachable through another scheme:

```swift
router.allowedSchemes = ["https"]
```

Schemes are compared without regard to case.
