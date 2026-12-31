---
title: "Remove routes"
description: "Remove one registration or all of them, for example when a feature goes away."
group: Guides
order: 11
---

# Remove routes

Remove a registration when the feature or screen that added it goes away.

## Remove one registration

Every `register` call returns a `PathwayRegistrationID`. You can ignore it, or pass it to `unregister(_:)` later:

```swift
import Foundation
import Pathways

var router = PathwayRouter()

let registration = router.register(host: "example.com", path: "/promotions") { _ in
    print("Promotions")
}

router.unregister(registration)

let handled = try router.handle(URL(string: "https://example.com/promotions")!)
// handled == false
```

Other registrations stay, including those for the same pattern. An unknown or already removed identifier does nothing.

## Hosts that are no longer admitted

When you remove the last registration for a host, the router [no longer admits that host](/docs/pathways-swift/documentation/hosts-and-schemes/). Registrations without a host and the fallback then stop receiving its URLs, unless it is the `baseHost`.

## Remove all registrations

```swift
router.reset()
```

`reset()` keeps `baseHost`, `allowedSchemes`, and `fallback`.
