---
title: "API overview"
description: "The public types of Pathways by task, with links to the API reference."
group: Reference
order: 2
---

<a id="content"></a>
<a id="pathways-module"></a>

# API overview

The package has one module, `Pathways`. This page groups its public types by task.

<a id="open-the-api-reference"></a>

[Open the API reference](/docs/pathways-swift/documentation/pathways/documentation/pathways/) for every declaration and its documentation comment.

<a id="read-the-guide-first"></a>

## Describe routes

- [`Pathway`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathway/): a route that encodes and decodes. See [Typed routes](/docs/pathways-swift/documentation/typed-routes/).
- [`PathwayDecodable`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwaydecodable/) and [`PathwayEncodable`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayencodable/): [one-way routes](/docs/pathways-swift/documentation/typed-routes/#one-way-routes).
- [`PathwayPatternProvider`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwaypatternprovider/): the `pattern` requirement that these protocols share.

## Encode and decode

- [`PathwayEncoder`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayencoder/): turns a route into a path or a URL. It is also a Combine `TopLevelEncoder`, where Combine exists. See [Encode and decode routes](/docs/pathways-swift/documentation/encode-and-decode/).
- [`PathwayDecoder`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwaydecoder/): turns a URL into a route. It is also a Combine `TopLevelDecoder`, where Combine exists.
- [`PathwayError`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayerror/): why a route could not be encoded or decoded. See [Handle errors](/docs/pathways-swift/documentation/encode-and-decode/#handle-errors).

## Route URLs

- [`PathwayRouter`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayrouter/): holds registrations and routes URLs. See [URL routing](/docs/pathways-swift/documentation/url-routing/).
- [`PathwayMatchPolicy`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwaymatchpolicy/): [prefix or exact matching](/docs/pathways-swift/documentation/url-routing/#prefix-and-exact-matching).
- [`PathwayRequest`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayrequest/): the URL and parameters that a handler receives. See [Read query and fragment parameters](/docs/pathways-swift/documentation/request-parameters/).
- [`PathwayHandlerResult`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayhandlerresult/): handled or declined. See [Decline a URL](/docs/pathways-swift/documentation/declining-urls/).
- [`PathwayRegistrationID`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayregistrationid/): identifies one registration. See [Remove routes](/docs/pathways-swift/documentation/removing-routes/).
- [`PathwayRouterError`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayroutererror/): an asynchronous handler met the synchronous `handle(_:)`. See [Await work in a handler](/docs/pathways-swift/documentation/async-handlers/).
- `View.onOpenURL(routingTo:onError:)`: routes URLs that SwiftUI opens. See [Open URLs in SwiftUI](/docs/pathways-swift/documentation/swiftui/).

## Replace or wrap the router

- [`PathwaysProviding`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwaysproviding/): the protocol of a router. Conform to it to write your own, for example one that logs every URL.
- [`PathwayHandler`](/docs/pathways-swift/documentation/pathways/documentation/pathways/pathwayhandler/): a synchronous or asynchronous handler, as the protocol's `register` requirements take it.

The migration guide has a [complete example of a router that wraps `PathwayRouter`](/docs/pathways-swift/documentation/migrating-to-2/#custom-pathwaysproviding-conformances).
