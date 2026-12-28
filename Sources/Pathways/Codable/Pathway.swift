import Foundation

/// Supplies the URL path pattern used to encode or decode a deep link.
///
/// A pattern contains literal path components and placeholders prefixed with
/// `:`. Each placeholder name must match a Codable coding key on the adopting
/// type.
///
/// ```swift
/// static let pattern = "/products/:productID"
/// ```
public protocol PathwayPatternProvider: Sendable {

    /// The path pattern for the adopting type.
    ///
    /// Use a leading slash and name placeholders with the corresponding Codable
    /// coding keys, such as `/users/:id`.
    static var pattern: String { get }
}

/// A type that can be decoded from a URL path using ``PathwayDecoder``.
///
/// - Important: Pathways supports only flat Codable models. Nested keyed
///   containers are unsupported, and arrays only as query fields.
public protocol PathwayDecodable: Decodable, PathwayPatternProvider {}

/// A type that can be encoded as a URL path using ``PathwayEncoder``.
///
/// - Important: Pathways supports only flat Codable models. Nested keyed
///   containers are unsupported, and arrays only as query fields.
public protocol PathwayEncodable: Encodable, PathwayPatternProvider {}

/// A type that can both encode to and decode from a URL path.
///
/// Adopt this protocol for route models used with both ``PathwayEncoder`` and
/// ``PathwayDecoder``.
///
/// - Important: Pathways supports only flat Codable models. Nested keyed
///   containers are unsupported, and arrays only as query fields.
public protocol Pathway: PathwayDecodable, PathwayEncodable {}

/// Matches decoded URL path components against a route pattern.
///
/// Each placeholder matches exactly one non-empty path component.
struct PathwayMatcher: Sendable {
    private enum Component: Sendable, Equatable {
        case literal(String)
        case placeholder
    }

    /// The pattern this matcher was created from.
    let pattern: String

    private let components: [Component]
    private let matching: PathwayMatchPolicy

    /// The index of the component that opens a fragment route, as `#complete`
    /// does in `/callback/#complete`, or `nil` when the pattern names none.
    private let fragmentIndex: Int?

    /// Creates a matcher whose `:` components are placeholders.
    init(pattern: String, matching: PathwayMatchPolicy) {
        self.pattern = pattern
        let parts = pattern.split(separator: "/")
        components = parts.map { $0.hasPrefix(":") ? .placeholder : .literal(String($0)) }
        fragmentIndex = parts.firstIndex { $0.hasPrefix("#") }
        self.matching = matching
    }

    /// Creates a matcher whose components are all literals.
    init(path: String, matching: PathwayMatchPolicy) {
        pattern = path
        let parts = path.split(separator: "/")
        components = parts.map { .literal(String($0)) }
        fragmentIndex = parts.firstIndex { $0.hasPrefix("#") }
        self.matching = matching
    }

    /// Matches the URL's path, and its fragment only when the pattern names a
    /// fragment route, so an anchor such as `/products/42#reviews` is ignored.
    /// The URL's fragment must start where the pattern's does, so an escaped
    /// `%23` in a path never reads as one.
    func matches(_ parts: PathwayURLParts) -> Bool {
        guard let fragmentIndex else {
            return matches(parts.pathComponents)
        }
        return parts.pathComponents.count == fragmentIndex && matches(parts.pathAndFragmentComponents)
    }

    func matches(_ pathComponents: [String]) -> Bool {
        switch matching {
            case .prefix:
                guard pathComponents.count >= components.count else {
                    return false
                }
            case .exact:
                guard pathComponents.count == components.count else {
                    return false
                }
        }
        return zip(components, pathComponents).allSatisfy { component, value in
            switch component {
                case let .literal(literal):
                    value == literal
                case .placeholder:
                    !value.isEmpty
            }
        }
    }

    /// Returns whether this matcher should win over another that matched the same path.
    ///
    /// At the first component where the patterns differ, a literal beats a
    /// placeholder. Otherwise the pattern with more components wins, then
    /// ``PathwayMatchPolicy/exact`` beats ``PathwayMatchPolicy/prefix``.
    func isMoreSpecific(than other: PathwayMatcher) -> Bool {
        for (lhs, rhs) in zip(components, other.components) {
            switch (lhs, rhs) {
                case (.literal, .placeholder):
                    return true
                case (.placeholder, .literal):
                    return false
                default:
                    continue
            }
        }
        if components.count != other.components.count {
            return components.count > other.components.count
        }
        return matching == .exact && other.matching == .prefix
    }
}
