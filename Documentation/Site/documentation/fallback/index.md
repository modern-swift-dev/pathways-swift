---
title: "Handle URLs that no route handles"
description: "Give the router one fallback for links that no registration handles."
group: Guides
order: 8
---

# Handle URLs that no route handles

Set a `fallback` to have one place for links that your app can't route, for example to show a general screen or to open the link in a browser.

```swift
import Foundation
import Pathways

func openInBrowser(_ url: URL) {
    print("Open \(url)")
}

var router = PathwayRouter()
router.register(host: "example.com", path: "/settings") { _ in
    print("Settings")
}

router.allowedSchemes = ["https"]
router.fallback = { request in
    openInBrowser(request.url)
}

let handled = try router.handle(URL(string: "https://example.com/pricing")!)
// handled == true
```

## When the fallback runs

The fallback runs when no registration matches the URL, or when every matching handler [declines](/docs/pathways-swift/documentation/declining-urls/). `handle(_:)` then returns `true`.

It does not run:

- for a URL that the router [does not admit](/docs/pathways-swift/documentation/hosts-and-schemes/), so `handle(_:)` returns `false`;
- after a decode error, which `handle(_:)` still throws.

Its request has no fragment parameters.

## Check the URL before you open it

Restrict `allowedSchemes` before you open a URL somewhere else. While `baseHost` is empty, the fallback also receives URLs without a host, whatever their scheme. That includes `mailto:`, `javascript:`, and `file:` URLs.
