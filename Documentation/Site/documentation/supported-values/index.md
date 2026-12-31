---
title: "Supported values and limits"
description: "The types that a route field can have, how they appear in a URL, and what is not supported."
group: Reference
order: 1
---

# Supported values and limits

The fields of a route can have these types, in the path and in the query.

| Type | Decodes from | Encodes as |
| --- | --- | --- |
| `String` | The component without its percent escapes | The value with percent escapes |
| `Bool` | `true` and `false` in any case, `1`, `0`, or a [flag](/docs/pathways-swift/documentation/query-fields/#flags) | `true` or `false` |
| Integers: `Int`, `UInt`, and the sized types | Digits with an optional sign. A number too large for the type is rejected. | Digits |
| `Int128`, `UInt128` | The same, on the system versions that have these types | Digits |
| `Float`, `Double` | A number, or a spelling of infinity. A finite number too large for the type is rejected. | Swift's description of the number |
| `Codable` enum with a raw value | Its raw value | Its raw value |
| Struct that encodes as one of these values, in a single-value container | That value | That value |
| `UUID` | The UUID text | The uppercase UUID text |
| `URL` | A non-empty URL string | The absolute string, with percent escapes |
| `Date` | ISO 8601, with a time zone, with or without a fraction of a second. Text after the date is rejected. | ISO 8601 in UTC, rounded to the millisecond |
| Optional | See [optional and missing values](/docs/pathways-swift/documentation/query-fields/#optional-and-missing-values) | A `nil` query field is left out |
| Array of the types above, without optional elements | Every query parameter with the name | One query parameter per element |

A date that rounds to a whole second encodes without a fraction. Encoding a date outside the years 0000 through 9999 throws.

## Not supported

- **Nested models.** A field can't be a struct with its own keys. This includes `Decimal`, which Foundation encodes as a nested model.
- **Enums with associated values.**
- **Arrays in a path.** Only a [query field](/docs/pathways-swift/documentation/query-fields/#arrays) can be an array.
- **Optional path segments and wildcards.** A placeholder matches exactly one non-empty component.

An unsupported field throws [`PathwayError`](/docs/pathways-swift/documentation/encode-and-decode/#handle-errors).

## Values in a placeholder

The encoder [throws](/docs/pathways-swift/documentation/encode-and-decode/#handle-errors) for a value that would not decode back, such as an empty one. It escapes a `/` in a value, and the router reads it back as part of the value.
