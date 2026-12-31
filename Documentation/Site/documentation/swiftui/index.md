---
title: "Open URLs in SwiftUI"
description: "Send the URLs that SwiftUI opens to a router, including universal links on macOS."
group: Guides
order: 2
---

# Open URLs in SwiftUI

Use `onOpenURL(routingTo:onError:)` when SwiftUI gives your app a link to open. Linux has no SwiftUI, so the modifier does not exist there.

## Route opened URLs

The modifier passes each URL to the router's async `handle(_:)`, so [asynchronous handlers](/docs/pathways-swift/documentation/async-handlers/) run. It gives routing errors to `onError`:

```swift title="ShopApp.swift"
import Pathways
import SwiftUI

struct ProductRoute: Pathway {
    static let pattern = "/products/:productID"

    let productID: Int
}

struct ContentView: View {
    var body: some View {
        Text("Shop")
    }
}

@main
struct ShopApp: App {
    let router: PathwayRouter = {
        var router = PathwayRouter()
        router.register(host: "example.com", ProductRoute.self) { route, _ in
            print("Open product \(route.productID)")
        }
        return router
    }()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL(routingTo: router) { error in
                    print("Could not route URL: \(error)")
                }
        }
    }
}
```

A URL that no registration handles is not an error. Set the router's [fallback](/docs/pathways-swift/documentation/fallback/) to handle it.

The modifier uses the router value that the view has when SwiftUI evaluates its `body`.

## Route universal links on macOS

On macOS, SwiftUI delivers universal links as user activities, and the modifier does not receive them. Route them too:

```swift
struct RootView: View {
    let router: PathwayRouter

    var body: some View {
        ContentView()
            .onOpenURL(routingTo: router) { error in
                print("Could not route URL: \(error)")
            }
            #if os(macOS)
            .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                guard let url = activity.webpageURL else {
                    return
                }
                Task {
                    do {
                        _ = try await router.handle(url)
                    } catch {
                        print("Could not route URL: \(error)")
                    }
                }
            }
            #endif
    }
}
```

## Links that arrive close together

Each URL is routed in its own task. When two links open in quick succession, a slow asynchronous handler for the first can finish after the handler for the second. If that would leave the wrong screen open, check after you await that the link is still the latest one, and only then navigate.

## See also

- [Await work in a handler](/docs/pathways-swift/documentation/async-handlers/)
- [Choose hosts and schemes](/docs/pathways-swift/documentation/hosts-and-schemes/)
