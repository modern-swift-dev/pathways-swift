---
title: "Typed routes"
description: "How a path pattern and a Codable struct describe one kind of link."
group: Learn
order: 1
---

# Typed routes

A typed route is a `Codable` struct with a path pattern. It describes one kind of link: the fixed parts of the path, and the values that change.

## Patterns and placeholders

A pattern has literal components and placeholders:

```swift
import Foundation
import Pathways

struct MemberRoute: Pathway {
    static let pattern = "/teams/:team_id/members/:member_id"

    let teamID: Int
    let memberID: UUID

    enum CodingKeys: String, CodingKey {
        case teamID = "team_id"
        case memberID = "member_id"
    }
}
```

- A literal component, such as `teams`, must appear as written. The comparison is case-sensitive.
- A placeholder starts with `:` and matches exactly one non-empty path component.
- The name of a placeholder is a coding key. Use `CodingKeys` when it differs from the property name.
- Write literals without percent escapes, as in `/my products/:id`. Encoding adds the escapes.

A field whose coding key is not a placeholder is a [query field](/docs/pathways-swift/documentation/query-fields/).

## One type for both directions

The pattern works in both directions. `PathwayEncoder` writes the values into the path, and `PathwayDecoder` reads them back:

```swift
let memberID = UUID(uuidString: "6F9619FF-8B86-D011-B42D-00C04FC964FF")!
let route = MemberRoute(teamID: 7, memberID: memberID)

let path = try PathwayEncoder.shared.encode(route)
// /teams/7/members/6F9619FF-8B86-D011-B42D-00C04FC964FF

let url = URL(string: "https://example.com\(path)")!
let decoded = try PathwayDecoder.shared.decode(MemberRoute.self, from: url)
// decoded.teamID == 7
```

## One-way routes

`Pathway` combines two protocols. Adopt one of them when a type only goes one way:

| Protocol | Use it for a type that |
| --- | --- |
| `Pathway` | you encode, decode, and register with a router |
| `PathwayDecodable` | you only decode |
| `PathwayEncodable` | you only encode, such as a link to a page of your web site |

```swift
struct HelpLink: PathwayEncodable {
    static let pattern = "/help/:topic"

    let topic: String
}

let help = try PathwayEncoder.shared.encode(HelpLink(topic: "billing"))
// /help/billing
```

A router only registers types that adopt `Pathway`.

## Flat models

A route holds single values: strings, numbers, identifiers, dates, and so on. It can't hold a struct with its own keys, and only a query field can be an array. [Supported values and limits](/docs/pathways-swift/documentation/supported-values/) has the list.

## See also

- [Encode and decode routes](/docs/pathways-swift/documentation/encode-and-decode/)
- [URL routing](/docs/pathways-swift/documentation/url-routing/)
