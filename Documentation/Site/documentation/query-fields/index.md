---
title: "Add query fields to a route"
description: "Decode and encode typed query parameters, including optional values, flags, and arrays."
group: Guides
order: 3
---

# Add query fields to a route

Use a query field for a typed value that belongs after the `?`, such as a page number. A field whose coding key is not a placeholder in the pattern is a query field. Its parameter has the same name as the key. The first samples use this route:

```swift
import Foundation
import Pathways

struct SearchRoute: Pathway {
    static let pattern = "/search/:category"

    let category: String
    let page: Int
    let campaign: String?
}
```

## Encode and decode query fields

```swift
let path = try PathwayEncoder.shared.encode(SearchRoute(category: "books", page: 2, campaign: nil))
// /search/books?page=2

let url = URL(string: "https://example.com/search/books?page=2&campaign=summer")!
let route = try PathwayDecoder.shared.decode(SearchRoute.self, from: url)
// route.page == 2, route.campaign == "summer"
```

The encoder writes query items in the order in which the model encodes them. A typed handler receives the route with its query fields filled, and it also receives all [query parameters](/docs/pathways-swift/documentation/request-parameters/).

## Optional and missing values

- An optional field can be absent. It decodes as `nil`, and encoding leaves it out, also when a hand-written `encode(to:)` encodes `nil`.
- A missing required field throws `PathwayError.notFound(key:)`. This is also true for a type that has its own value for input that it can't decode.
- A query value can be empty, unlike a path component. `?campaign=` decodes as an empty string.

## Flags

A `Bool` field is `true` for a flag without a value, `?debug` or `?debug=`. It also accepts the [spellings of a `Bool`](/docs/pathways-swift/documentation/supported-values/).

<!-- separate example -->

```swift
import Foundation
import Pathways

struct LogRoute: Pathway {
    static let pattern = "/logs"

    let debug: Bool?
}

let url = URL(string: "https://example.com/logs?debug")!
let route = try PathwayDecoder.shared.decode(LogRoute.self, from: url)
// route.debug == true
```

## Arrays

An array field collects every parameter with its name, in URL order. Encoding writes one parameter per element:

<!-- separate example -->

```swift
import Foundation
import Pathways

struct TagRoute: Pathway {
    static let pattern = "/articles"

    let tag: [String]
}

let url = URL(string: "https://example.com/articles?tag=swift&tag=ios")!
let route = try PathwayDecoder.shared.decode(TagRoute.self, from: url)
// route.tag == ["swift", "ios"]

let path = try PathwayEncoder.shared.encode(route)
// /articles?tag=swift&tag=ios
```

A missing array field decodes as empty, or as `nil` when it is optional. An empty array writes no parameters. An array can't fill a path placeholder, and it can't hold another array.

When a name repeats and the field is not an array, the last value wins.

## See also

- [Supported values and limits](/docs/pathways-swift/documentation/supported-values/)
- [Read query and fragment parameters](/docs/pathways-swift/documentation/request-parameters/)
