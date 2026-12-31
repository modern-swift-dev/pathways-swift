---
title: "Read query and fragment parameters"
description: "Read parameters in a handler, get the original URL, and accept parameters in the URL fragment."
group: Guides
order: 4
---

# Read query and fragment parameters

Use this when a handler needs parameters that are not [fields of a route](/docs/pathways-swift/documentation/query-fields/), needs the original URL, or serves a sign-in redirect that puts values after `#`. The samples on this page use these declarations:

```swift
import Foundation
import Pathways

var router = PathwayRouter()

func search(_ terms: [String]) {
    print(terms)
}

func completeSignIn(token: String?) {
    print(token ?? "no token")
}
```

## Read a dictionary

A handler can take the query parameters as a `[String: String]`:

```swift
router.register(host: "example.com", path: "/settings") { query in
    print("Tab: \(query["tab"] ?? "general")")
}
```

- A parameter without a value, such as `?debug`, is an empty string.
- When a name repeats, the last value wins.
- A `+` stays a plus sign. A link must write a space as `%20`.

## Read the request

A request handler receives a `PathwayRequest` instead of the dictionary. It has the original `url`, the same `parameters` dictionary, and the ordered `queryItems`. The items keep every value of a repeated name, and a flag without a value is `nil`. A request handler returns [whether it handled the URL](/docs/pathways-swift/documentation/declining-urls/):

```swift
router.register(host: "example.com", path: "/search") { request in
    search(request.queryItems.filter { $0.name == "q" }.compactMap(\.value))
    return .handled
}
```

A typed handler can take the request as its second argument in the same way.

To unit test code that takes a request, create one with `PathwayRequest(url:)`.

## Accept parameters in the fragment

Handlers receive query parameters only, unless a registration sets `supportFragmentParams`. Then it also receives the parameters that follow a `?` in the fragment. Fragment support is experimental.

```swift
router.register(
    host: "example.com",
    path: "/callback/#complete",
    supportFragmentParams: true
) { parameters in
    completeSignIn(token: parameters["token"])
}

_ = try router.handle(URL(string: "https://example.com/callback#complete?token=abc")!)
```

A fragment parameter wins over a query parameter with the same name. In `queryItems`, the fragment items come after the query items. A typed registration that sets `supportFragmentParams` also decodes its query fields from the fragment.

## Match a fragment route

A fragment takes part in matching only when the pattern names one, as `/callback/#complete` does. The URL's fragment must then start where the pattern's does. `/callback/%23complete` has no fragment, so it does not match. When a pattern names no fragment, the router ignores the URL's fragment.

The encoder writes the query of such a route before the `#`:

```swift
struct SignInRoute: Pathway {
    static let pattern = "/callback/#complete"

    let token: String
}

let path = try PathwayEncoder.shared.encode(SignInRoute(token: "abc"))
// /callback/?token=abc#complete
```

That URL decodes with or without `supportFragmentParams`.

## Read a fragment without a question mark

Some sign-in services redirect to a URL such as `https://example.com/callback#access_token=abc`. These parameters are not after a `?`, so the router does not deliver them. Read them from the request's URL:

<!-- separate example -->

```swift
import Foundation
import Pathways

var router = PathwayRouter()

router.register(host: "example.com", path: "/callback") { request in
    let fragment = URLComponents(url: request.url, resolvingAgainstBaseURL: true)?.percentEncodedFragment
    var parameters = URLComponents()
    parameters.percentEncodedQuery = fragment
    guard let token = parameters.queryItems?.first(where: { $0.name == "access_token" })?.value else {
        return .declined
    }
    print("Signed in with \(token)")
    return .handled
}
```
