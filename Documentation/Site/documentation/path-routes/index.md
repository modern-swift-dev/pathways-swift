---
title: "Register a path without a model"
description: "Route a fixed path to a handler when the path has no typed values."
group: Guides
order: 7
---

# Register a path without a model

Register a path when a link has no typed values in it, such as a settings screen. The handler receives the [query parameters](/docs/pathways-swift/documentation/request-parameters/).

```swift
import Foundation
import Pathways

var router = PathwayRouter()

router.register(host: "example.com", path: "/settings") { query in
    print("Settings tab: \(query["tab"] ?? "general")")
}

_ = try router.handle(URL(string: "https://example.com/settings?tab=privacy")!)
```

## Match the whole path

A path registration matches by prefix, so `/settings` also matches `/settings/privacy`. Pass `matching: .exact` when the whole path must match:

```swift
router.register(host: "example.com", path: "/about", matching: .exact) { _ in
    print("About")
}
```

## Limits

- A path has no placeholders. Its components are compared as written. Use a [typed route](/docs/pathways-swift/documentation/typed-routes/) for values.
- A path can name a [fragment route](/docs/pathways-swift/documentation/request-parameters/#match-a-fragment-route).

[URL routing](/docs/pathways-swift/documentation/url-routing/#prefix-and-exact-matching) explains how both kinds of matching work.
