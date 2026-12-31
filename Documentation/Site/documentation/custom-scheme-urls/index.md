---
title: "Route custom-scheme URLs"
description: "Register routes for links such as myapp://products/42 and myapp:///products/42."
group: Guides
order: 5
---

# Route custom-scheme URLs

A link with your own scheme, such as `myapp://products/42`, comes in two shapes. Each shape needs its own registration. The samples on this page use these declarations:

```swift
import Foundation
import Pathways

var router = PathwayRouter()

func showProduct(_ id: Int) {
    print("Product \(id)")
}
```

## With a host

In `myapp://products/42`, Foundation reads `products` as the host and `/42` as the path. Register for that host, with a pattern that starts after it:

```swift
struct ProductIDRoute: Pathway {
    static let pattern = "/:productID"

    let productID: Int
}

router.register(host: "products", ProductIDRoute.self) { route, _ in
    showProduct(route.productID)
}

_ = try router.handle(URL(string: "myapp://products/42")!)
```

## Without a host

`myapp:///products/42`, with three slashes, has no host, and its path is `/products/42`. Such a URL reaches only registrations without a host, and only while `baseHost` is empty, which is the default:

```swift
struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

router.register(ProductRoute.self) { route, _ in
    showProduct(route.productID)
}

_ = try router.handle(URL(string: "myapp:///products/42")!)
```

A registration with a host never matches a URL without one. [`allowedSchemes`](/docs/pathways-swift/documentation/hosts-and-schemes/#restrict-the-schemes) applies to both shapes.

To route web links with the same registration, see [Choose hosts and schemes](/docs/pathways-swift/documentation/hosts-and-schemes/#route-web-links-without-a-host).
