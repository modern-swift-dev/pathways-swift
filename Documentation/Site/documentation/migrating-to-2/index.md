---
title: "Migrating to 2.0"
description: "Every breaking change in Pathways 2.0 and how to update your code."
group: Guides
order: 12
---

<a id="content"></a>

# Migrating to 2.0

Pathways 2.0 matches URLs more strictly, reports richer errors, and grows the router API. This guide lists every breaking change since 1.1.2: what changed, why, and what you must do. Entries marked **No action** change behavior without requiring code edits, but check them against code that relied on the old behavior.

## Update the dependency

```swift title="Package.swift"
.package(
    url: "https://github.com/modern-swift-dev/pathways-swift.git",
    from: "{{version}}"
)
```

### Version 1.2.0 already breaks 1.1.2 code

**What changed:** Version 1.2.0 contains many of the changes in this guide, including the rename to `PathwayRouter`. SwiftPM treats it as compatible with 1.1.2, so a project that declares `from: "1.1.2"` can update to 1.2.0 and stop compiling.

**Why:** These changes were tagged as a minor version before 2.0.0 was released.

**What to do:** Migrate to 2.0.0 or newer. To stay on 1.1.2 until you do, require that exact version:

```swift title="Package.swift"
.package(
    url: "https://github.com/modern-swift-dev/pathways-swift.git",
    exact: "1.1.2"
)
```

### Lower deployment targets

**What changed:** 1.1.2 required macOS 15, iOS 18, tvOS 18, and watchOS 10. 2.0 supports macOS 13, iOS 16, tvOS 16, watchOS 9, and visionOS 1.

**Why:** Nothing in the package needs the newer releases; these are the first releases with every Foundation API the package uses.

**What to do:** **No action.** Apps can now adopt Pathways on older systems.

## Router

### `Pathways` is now `PathwayRouter`

**What changed:** The router type is renamed from `Pathways` to `PathwayRouter`.

**Why:** The type shared the module's name, so module-qualified names such as `Pathways.PathwayError` failed to resolve.

**What to do:** Replace `Pathways()` with `PathwayRouter()`, and update type annotations.

<!-- not compiled: 1.1.2 code, which 2.0 rejects -->
```swift
// 1.1.2
var router = Pathways()
```

```swift
// 2.0
import Foundation
import Pathways

var router = PathwayRouter()
```

### Await `handle(_:)` in asynchronous code

**What changed:** Routers gain an async `handle(_:)` beside the synchronous one, so handlers can `await`. In an `async` context, such as a `Task` or an `async` function, Swift selects the async overload, and `try router.handle(url)` no longer compiles: "expression is 'async' but is not marked with 'await'".

**Why:** Asynchronous handlers, for example ones that load data before navigating, need an asynchronous entry point. The synchronous `handle(_:)` stays for synchronous callers.

**What to do:** Write `try await router.handle(url)` in asynchronous code. The async `handle(_:)` runs synchronous handlers exactly as the synchronous one does. Synchronous code needs no change.

<!-- not compiled: 1.1.2 code, which 2.0 rejects -->
```swift
// 1.1.2
@MainActor func open(_ url: URL) async throws -> Bool {
    try router.handle(url)
}
```

```swift
// 2.0
@MainActor func open(_ url: URL) async throws -> Bool {
    try await router.handle(url)
}
```

The synchronous `handle(_:)` never skips an asynchronous handler: when it selects one, it throws `PathwayRouterError.asyncHandlerRequiresAsyncHandle`. This only affects code that registers asynchronous handlers.

### URLs without a host are routed

**What changed:** A URL without a host, such as `myapp:///products/42`, was always rejected. It now reaches hostless registrations while `baseHost` is empty. Host-specific registrations never match it. `PathwayDecoder` decodes such URLs too.

**Why:** Custom-scheme deep links often take this shape, and there was no way to route them.

**What to do:** Nothing, unless you relied on such URLs being rejected. In that case set `baseHost`, restrict `allowedSchemes`, or register the routes for a specific host.

### `register` returns a registration identifier

**What changed:** Every `register` call returns a `PathwayRegistrationID` that `unregister(_:)` accepts to remove only that registration. Removing the last registration for a host also stops the router from admitting that host for hostless registrations and the fallback.

**Why:** Apps that register routes per feature or screen can remove their own routes without `reset()`.

**What to do:** **No action.** The result is discardable, so existing calls compile without warnings.

### Unrouted URLs can reach a fallback

**What changed:** A router can be given an optional `fallback` that receives URLs no registration handles. When it runs, `handle(_:)` returns `true`.

**Why:** Apps want one place to handle links they cannot route.

**What to do:** **No action.** Without a fallback, `handle(_:)` returns `false` for unmatched URLs as before.

## Matching and precedence

### Prefixes match whole path components

**What changed:** Prefix matching compared raw strings, so `/settings` also matched `/settings-legacy`, and `/about` matched `/aboutus`. A prefix now ends on a path component boundary, for path and typed registrations alike.

**Why:** A registration for `/settings` should not handle an unrelated route that only shares its spelling.

**What to do:** Register each route that relied on a partial-component match separately, or use a placeholder.

### Each placeholder matches exactly one path component

**What changed:** Under the default prefix policy, a placeholder could span several path components, so `/users/:id/posts/:postID` matched `/users/1/2/posts/3` and decoded `postID` as `"posts"`. A placeholder now matches exactly one non-empty component under both policies.

**Why:** The decoder reads values by position, so spanning placeholders produced wrong values.

**What to do:** Nothing for well-formed URLs. URLs with extra components inside a pattern no longer match it.

### Registered paths are normalized

**What changed:** The registered path kept its slashes verbatim. A registration for `"settings"` never matched, and one for `"/settings/"` matched only longer paths, such as `/settings/privacy`. Slashes at either end of a registered path no longer matter, and repeated slashes inside it count as one: `/a//b` now matches `/a/b`, where it used to match `/a//b`. Repeated slashes in an incoming URL still count, so a URL with `/a//b` doesn't match that registration.

**Why:** Trailing or missing slashes in a registration are not meaningful.

**What to do:** Nothing for most apps: registrations with extra or missing slashes now match the path they name. If you registered a path with repeated slashes to receive URLs that contain them, such URLs no longer reach it.

### The most specific registration wins

**What changed:** Precedence compared pattern strings, and `:` sorts after digits, `-`, and `.`, so a typed `/v/:id` could beat a literal `/v/2`. Matching registrations are now ranked by specificity: at the first path component where two patterns differ, a literal beats a placeholder; otherwise the longer pattern wins, then exact matching beats prefix matching, then a host-specific registration beats a hostless one. Equally specific registrations keep the first one registered.

**Why:** The previous order depended on character sorting rather than on what a pattern matches.

**What to do:** Review routes whose patterns overlap. If the wrong handler runs, make the intended one more specific, for example with a literal component or `matching: .exact`.

### Anchors do not affect matching

**What changed:** A URL's fragment always counted as extra path components, so `/products#top` matched `/products/:id` with `id` set to `#top`, and `/products/42#reviews` failed exact matching. The fragment now takes part in matching only for a pattern that names a fragment route, such as `/callback/#complete`.

**Why:** Web links often carry an anchor that has nothing to do with the route.

**What to do:** Nothing, unless a placeholder was meant to receive the fragment. In that case name the fragment route in the pattern.

### Schemes can be restricted

**What changed:** The router ignored the URL scheme, so `ftp://example.com/a` reached the same handler as `https://example.com/a`. Routers gain `allowedSchemes`, compared case-insensitively. URLs whose scheme is not listed are rejected: `handle(_:)` returns `false` and the fallback does not run.

**Why:** A path should not be reachable through a scheme the app never meant to accept.

**What to do:** **No action** for routers: the default, `nil`, accepts any scheme as before. To restrict routing, set `router.allowedSchemes = ["https"]`. Custom `PathwaysProviding` conformances must implement the new property (see below).

### URLs without a scheme are rejected

**What changed:** A URL without a scheme, such as `//example.com/a`, reached path handlers, while typed handlers threw a decode error for it. The router now rejects such URLs: `handle(_:)` returns `false` and the fallback does not run.

**Why:** Every URL an app is asked to open has a scheme, and typed and path registrations should agree on which URLs they accept.

**What to do:** Give the URL a scheme before routing it, for example by resolving it against your app's base URL.

### Hosts compare case-insensitively

**What changed:** `https://EXAMPLE.com/a` was rejected for a registration on `example.com`. Registered hosts, `baseHost`, and incoming hosts are now compared case-insensitively, and `registeredHosts()` returns lowercased hosts.

**Why:** URL hosts are case-insensitive.

**What to do:** Compare `registeredHosts()` results against lowercased hosts.

### Handlers can decline

**What changed:** A request handler can return `.declined`, and routing falls through to the next most specific matching registration. `handle(_:)` returns `false` when every match declines.

**Why:** A handler may decide at runtime that it cannot handle a URL, for example while a feature flag is off.

**What to do:** **No action.** Handlers that receive the parameter dictionary don't return a result and always count as handled.

## Parameters

### Valueless parameters are empty strings

**What changed:** A parameter without a value, such as `?debug`, disappeared from the handler's dictionary, and a later valueless `name` even removed an earlier `name=value`. Valueless parameters are now delivered as empty strings, in query and fragment parameters alike.

**Why:** Flags were impossible to detect.

**What to do:** Test flags with `parameters["debug"] != nil`. If you need every value of a repeated name, receive a `PathwayRequest` and read its `queryItems`; a request handler returns whether it handled the URL.

```swift
router.register(host: "example.com", path: "/search") { request in
    let isDebug = request.parameters["debug"] != nil
    let tags = request.queryItems.filter { $0.name == "tag" }.compactMap(\.value)
    print("Debug: \(isDebug), tags: \(tags)")
    return .handled
}
```

### Fragment values keep equals signs

**What changed:** A fragment parameter whose value contains `=`, such as `#complete?token=YWI=`, was dropped. It is now split at the first `=`, like a query parameter.

**Why:** Tokens are often Base64 and end in `=` padding.

**What to do:** **No action.**

## Codable models

### Fields that are not placeholders map to query parameters

**What changed:** For a model field whose coding key is not a pattern placeholder, decoding threw `notFound` when the field was required and always gave `nil` when it was optional. Encoding a value for it threw `notEncodable`. Such fields now map to same-named query parameters: decoding reads them from the URL's query, optional ones may be absent, and encoding writes them as query items.

**Why:** Route models can carry typed query values such as a campaign or page number.

**What to do:** If a model has a field that must not appear in URLs, leave it out of `CodingKeys` and give it a default value. Code that expected these models to fail now receives values, and optional fields that were always `nil` now receive the same-named query parameter from the URL.

```swift
struct SearchRoute: Pathway {
    static let pattern = "/search/:category"

    let category: String
    let page: Int
    let campaign: String?
}

let path = try PathwayEncoder.shared.encode(SearchRoute(category: "books", page: 2, campaign: nil))
// /search/books?page=2
```

### Errors identify the failing key and value

**What changed:** `PathwayError.notDecodable` and `.notEncodable` now carry `key` and `value`, and `.notFound` carries `key`, naming the placeholder or query parameter and the offending value. Every error has a readable `description`. Raw-value enums and UUIDs that fail to decode now throw `PathwayError.notDecodable` instead of a `DecodingError`.

**Why:** Debugging a broken deep link meant guessing which placeholder was wrong.

**What to do:** Patterns that name only the kind, such as `catch PathwayError.notDecodable` or `case .notFound:`, keep working. Replace equality checks against bare cases with a pattern match or the full value, and catch `PathwayError` where you caught `DecodingError` for enum or UUID values.

<!-- not compiled: 1.1.2 code, which 2.0 rejects -->
```swift
// 1.1.2
if error as? PathwayError == .notFound {
    showMissingValue()
}
```

```swift
// 2.0
func report(_ error: any Error) {
    if case .notFound(let key) = error as? PathwayError {
        print("Missing value: \(key ?? "unknown")")
    }
}
```

### Nested models are rejected when decoding

**What changed:** The decoder handed nested models the top-level placeholders, so an `Inner.id` property was read from the route's `:id`. Decoding a nested keyed container now throws `PathwayError.unsupported`, matching the encoder.

**Why:** Silently reusing top-level values produced wrong models.

**What to do:** Flatten nested models into the route.

### Empty values, dot segments, and explicit nil cannot be encoded

**What changed:** Encoding an empty string produced a path such as `/names/` that the decoder rejects, and an explicit `nil` wrote the text `nil` into the path. A placeholder value of `.` or `..` produced a path that URL resolution collapses into a different route. All of them now throw `PathwayError.notEncodable(key:value:)`. After 2.1.0, an explicit `nil` for a query field is [omitted instead](#explicit-nil-query-fields-are-omitted).

**Why:** Encoding must not produce a path that does not decode back to the same model.

**What to do:** Validate values before encoding, or catch the error.

### Literal components are escaped when encoding

**What changed:** A pattern's literal components were written as declared, so `/my products/:id` encoded to a path with a space and `/what?/:id` to one that read as a query. They are now percent-encoded; the `#` that opens a fragment route is kept.

**Why:** Encoding must produce a valid path that decodes back to the same model.

**What to do:** Declare literals unescaped, as matching has always compared them. If you declared one percent-encoded for the encoder, such as `/my%20products`, write `/my products`.

### Encoding against a base URL returns a non-optional URL

**What changed:** `PathwayEncoder.encode(_:relativeTo:)` returned `URL?` and could also throw. It now returns `URL`, and throws `PathwayError.notEncodable(key:value:)` when Foundation cannot construct the URL.

**Why:** Callers had to handle two kinds of failure for one operation.

**What to do:** Remove the optional handling around the call.

<!-- not compiled: 1.1.2 code, which 2.0 rejects -->
```swift
// 1.1.2
guard let url = try PathwayEncoder.shared.encode(route, relativeTo: base) else {
    return
}
```

```swift
// 2.0
func link(to route: SearchRoute, relativeTo base: URL) throws -> URL {
    try PathwayEncoder.shared.encode(route, relativeTo: base)
}
```

### Dates keep fractional seconds

**What changed:** Dates were encoded without fractional seconds, so they did not round-trip, and decoding rejected timestamps such as `2026-01-01T00:00:00.123Z`. Dates are now rounded to the nearest millisecond: those with a fractional part encode with milliseconds, those that round to a whole second keep the short form, and decoding accepts both. Encoding a date outside the years 0000 through 9999, or one that is not finite, throws `PathwayError.notEncodable(key:value:)`.

**Why:** A decoded date should equal the encoded one.

**What to do:** Update code that parses Pathways-encoded dates with a formatter that lacks fractional seconds.

## Custom `PathwaysProviding` conformances

**What changed:** The protocol's requirements changed shape, and new ones were added.

**Why:** Collapsing the registration requirements keeps new handler forms from multiplying them, and the new router features need to be reachable through the protocol.

**What to do:** Code that only calls the protocol needs no further changes. A type that implements it must adopt the 2.0 requirements:

- The eight `register` requirements are now two: one typed and one path registration, each taking an optional `host`, the `matching` policy, the `supportFragmentParams` flag, and a `PathwayHandler` (`PathwayHandler<Void>` for paths), and returning a `PathwayRegistrationID`. Protocol-extension conveniences provide every previous spelling plus the request, declining, and asynchronous handler forms.
- New requirements: `allowedSchemes`, `fallback`, the async `handle(_:)`, and `unregister(_:)`. Implement both forms of `handle(_:)`: a type without the async one still compiles, because the synchronous form satisfies both requirements, but it throws `PathwayRouterError.asyncHandlerRequiresAsyncHandle` when it reaches an asynchronous handler.

A conformance that wraps `PathwayRouter`, for example to log every URL, looks like this:

```swift
struct LoggingRouter: PathwaysProviding {
    private var router = PathwayRouter()

    var baseHost: String {
        get { router.baseHost }
        set { router.baseHost = newValue }
    }

    var allowedSchemes: Set<String>? {
        get { router.allowedSchemes }
        set { router.allowedSchemes = newValue }
    }

    var fallback: (@MainActor @Sendable (PathwayRequest) -> Void)? {
        get { router.fallback }
        set { router.fallback = newValue }
    }

    @discardableResult
    mutating func register<T: Pathway>(
        host: String?,
        _ type: T.Type,
        matching: PathwayMatchPolicy,
        supportFragmentParams: Bool,
        handler: PathwayHandler<T>
    ) -> PathwayRegistrationID {
        router.register(host: host, type, matching: matching, supportFragmentParams: supportFragmentParams, handler: handler)
    }

    @discardableResult
    mutating func register(
        host: String?,
        path: String,
        matching: PathwayMatchPolicy,
        supportFragmentParams: Bool,
        handler: PathwayHandler<Void>
    ) -> PathwayRegistrationID {
        router.register(host: host, path: path, matching: matching, supportFragmentParams: supportFragmentParams, handler: handler)
    }

    @MainActor func handle(_ url: URL) throws -> Bool {
        print("Routing \(url)")
        return try router.handle(url)
    }

    @MainActor func handle(_ url: URL) async throws -> Bool {
        print("Routing \(url)")
        return try await router.handle(url)
    }

    mutating func unregister(_ registration: PathwayRegistrationID) {
        router.unregister(registration)
    }

    mutating func reset() {
        router.reset()
    }

    func registeredHosts() -> [String] {
        router.registeredHosts()
    }

    func registeredPatterns() -> [String] {
        router.registeredPatterns()
    }
}
```

## New in 2.0

These additions need no migration. The sidebar lists the guide for each of them.

- Handlers can receive a `PathwayRequest` with the original URL, the parameter dictionary, and every query item in order, and return whether they handled the URL.
- Handlers can decline a URL, and a router-wide `fallback` handles URLs nothing else handles.
- Asynchronous handlers and an async `handle(_:)`.
- `unregister(_:)` removes a single registration.
- Route models can decode and encode typed query parameters, and typed registrations that support fragment parameters decode fields from them.
- Custom-scheme URLs without a host can be routed.
- Array query fields decode every repeated query item and encode one item per element.
- `URL` fields decode from and encode to their string form.
- `Bool` fields accept `1` and `0`, `true` and `false` in any case, and valueless flags such as `?debug`.
- `onOpenURL(routingTo:onError:)` routes URLs opened in a SwiftUI view hierarchy.

## Changes after 2.1.0

These behavior changes come in the first release after 2.1.0.

### Fragment patterns need a fragment

**What changed:** A pattern such as `/channels/#swift` also matched `/channels/%23swift`, whose escaped `#` is ordinary path text. It now matches only a URL whose fragment starts where the pattern's does, such as `/channels#swift`. Fragment routes also match with one trailing slash under `.exact`, and an empty fragment route such as `/app/#/` now matches.

**Why:** Comparing the path and the fragment as one list mixed them up: `/items#top/#edit` decoded against `/items/:id/#edit` with `id` set to `#top`.

**What to do:** Nothing, unless you relied on `%23` matching. In that case declare the channel as a placeholder, such as `/channels/:name`, which decodes `%23swift` as `#swift`.

### Fragment routes encode their query before the fragment

**What changed:** A model with the pattern `/callback/#complete` and a `token` field encoded to `/callback/#complete?token=a`. It now encodes to `/callback/?token=a#complete`.

**Why:** A query after the `#` is part of the fragment, so decoding the encoded URL threw `notFound` for required fields and lost optional and array fields.

**What to do:** Update web pages that read these parameters from the fragment of a generated URL to read them from the query. Incoming URLs that carry parameters after the fragment route still decode when the registration sets `supportFragmentParams: true`.

### Missing required fields always throw

**What changed:** A required query field that was absent from the URL could still decode when its type handled the failure itself: an enum became its `.unknown` case, and a property wrapper that uses `try?` became `nil`. Decoding now throws `PathwayError.notFound(key:)` for the field, as `JSONDecoder` reports a missing key. A value that is present but invalid still uses the type's own fallback.

**Why:** The handler ran with a value that the URL never contained.

**What to do:** Declare a field that may be absent as optional. Where a property wrapper supplied `nil` for an absent field, use a plain optional property instead, or decode the field yourself in `init(from:)`.

### Dates with trailing text and overflowing numbers are rejected

**What changed:** Text after a valid date was ignored, so `2023-11-14T22:13:20Zgarbage` decoded, and a number too large for its type, such as `1e400` for a `Double`, decoded as infinity. Both now throw `PathwayError.notDecodable(key:value:)`.

**Why:** Other malformed values already throw, and converting an infinite value to an `Int` in a handler crashes the app.

**What to do:** **No action** for well-formed values.

### URLs with an undecodable host are rejected

**What changed:** A host whose percent-escapes are not valid UTF-8, as in `https://%FF.example.com/a`, was treated as no host. While `baseHost` was empty, such a URL reached hostless registrations and the fallback. The router now rejects it.

**Why:** Only URLs that really have no host should reach the handlers for them.

**What to do:** **No action.**

### Rare parameters are no longer lost

**What changed:** A fragment parameter whose value is not valid UTF-8 was dropped. It is now delivered without a value, like a standard parameter, and still wins over a standard one of the same name. A fragment-only URL relative to a base, such as `#complete`, now keeps the base's query. A byte-order mark at the start of a value is kept.

**Why:** Handlers should receive every parameter in the URL.

**What to do:** **No action.**

### Explicit nil query fields are omitted

**What changed:** A hand-written `encode(to:)` that encoded `nil` for a query field threw `notEncodable`. The field is now left out of the URL. For a placeholder or an array element, an explicit `nil` still throws.

**Why:** Synthesized models already leave out optional fields that are `nil`.

**What to do:** **No action.**
