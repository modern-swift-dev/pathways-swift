---
title: "Decline a URL"
description: "Let a handler refuse a URL at run time, so that the next matching registration can handle it."
group: Guides
order: 9
---

# Decline a URL

A handler can find out at run time that it can't handle a URL, for example while a feature is turned off. A request handler returns `.declined`, and the router tries the next most specific matching registration. It returns `.handled` to stop.

```swift
import Foundation
import Pathways

let isCheckoutEnabled = false

var router = PathwayRouter()

router.register(host: "example.com", path: "/checkout") { _ in
    guard isCheckoutEnabled else {
        return .declined
    }
    print("Open checkout")
    return .handled
}

let handled = try router.handle(URL(string: "https://example.com/checkout")!)
// handled == false: every match declined, and there is no fallback
```

A handler that takes the parameter dictionary returns no result and always counts as handled. A typed route that can't be decoded still throws: declining is the handler's choice only.

## Write `return`

Write `return` when the handler only calls a function that returns a `PathwayHandlerResult`:

```swift
func openCart() -> PathwayHandlerResult {
    isCheckoutEnabled ? .handled : .declined
}

router.register(host: "example.com", path: "/cart") { _ in
    return openCart()
}
```

Without `return`, as in `{ _ in openCart() }`, Swift selects the handler form that takes the dictionary. That form ignores the result, so a `.declined` is lost. The compiler warns that the result of the call is unused.

You can also annotate the closure, as in `{ _ -> PathwayHandlerResult in openCart() }`.
