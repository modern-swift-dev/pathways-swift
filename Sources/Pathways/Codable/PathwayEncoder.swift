#if canImport(Combine)
    import Combine
#endif
import Foundation

/// Encodes flat ``PathwayPatternProvider`` values as URL paths.
///
/// The encoder substitutes the pattern's `:` placeholders with the Codable
/// values and percent-encodes them and the pattern's literal components. Coding keys
/// that are not pattern placeholders are written as query items, in encoding
/// order.
///
/// - Important: Values must conform to both `Encodable` and
///   ``PathwayPatternProvider`` at runtime. Pathways supports only flat Codable
///   models.
public final class PathwayEncoder: Sendable {

    /// A shared encoder instance.
    public static let shared = PathwayEncoder()

    /// Creates a deep-link encoder.
    public init() {}

    /// Encodes a value as the path defined by its pattern.
    ///
    /// A query field that is `nil` is omitted, whether a hand-written
    /// `encode(to:)` skips it or encodes `nil` explicitly.
    ///
    /// - Parameter value: A flat Encodable value that also conforms to
    ///   ``PathwayPatternProvider``.
    /// - Returns: A percent-encoded path beginning with `/`, followed by a
    ///   query string when the value has non-placeholder fields. The query
    ///   precedes a fragment route, as in `/callback/?token=a#complete`.
    /// - Throws: ``PathwayError/notEncodable(key:value:)`` when `value` does
    ///   not provide a compatible pattern, leaves a placeholder unfilled
    ///   (including an omitted optional value), fills one with an empty value,
    ///   `.`, `..`, or an explicit `nil`, has a `nil` array element, or cannot
    ///   be represented by it; throws
    ///   ``PathwayError/unsupported`` for nested models and for arrays
    ///   other than query fields.
    public func encode(_ value: some Encodable) throws -> String {
        guard let encodableType = value as? (any PathwayPatternProvider) else {
            throw PathwayError.notEncodable(key: nil, value: nil)
        }

        let encoder = PathwayEncoderImpl(pattern: type(of: encodableType).pattern)
        try value.encode(to: encoder)
        return try encoder.result
    }

    /// Encodes a value as a URL relative to a base URL.
    ///
    /// A query field that is `nil` is omitted, whether a hand-written
    /// `encode(to:)` skips it or encodes `nil` explicitly.
    ///
    /// - Parameters:
    ///   - value: A flat Encodable value that also conforms to
    ///     ``PathwayPatternProvider``.
    ///   - relativeTo: The base URL used to resolve the encoded path.
    /// - Returns: The resolved URL.
    /// - Throws: ``PathwayError/notEncodable(key:value:)`` when `value` does
    ///   not provide a compatible pattern, leaves a placeholder unfilled
    ///   (including an omitted optional value), fills one with an empty value,
    ///   `.`, `..`, or an explicit `nil`, has a `nil` array element, or cannot
    ///   be represented by it as a URL; throws
    ///   ``PathwayError/unsupported`` for nested models and for arrays
    ///   other than query fields.
    public func encode(_ value: some Encodable, relativeTo: URL) throws -> URL {
        let path = try encode(value)
        guard let url = URL(string: path, relativeTo: relativeTo) else {
            throw PathwayError.notEncodable(key: nil, value: path)
        }
        return url
    }
}

#if canImport(Combine)
    extension PathwayEncoder: TopLevelEncoder {
        /// The output type produced by this top-level encoder.
        public typealias Output = String
    }
#endif

/// Internal implementation of the encoder, that actually does the parsing, and validations
private class PathwayEncoderImpl: Encoder {
    var codingPath: [any CodingKey] = []

    var userInfo: [CodingUserInfoKey: Any] = [:]

    var isUnsupported = false

    /// Whether an array element is being encoded, so a nested array is rejected.
    var isEncodingElement = false

    /// Where the query items of an array begin whose last element failed.
    var failedArrayStart: Int?

    private var pattern: [String]

    /// The index of the component that opens the fragment route, if any.
    private let fragmentIndex: Int?
    private var placeholderIndices: [String: [Int]] = [:]
    private var queryItems: [String] = []

    func replace(key: String, value: String) throws {
        discardFailedArray()
        guard !isUnsupported else {
            throw PathwayError.unsupported
        }
        guard placeholderIndices[key] != nil else {
            try appendQueryItem(key: key, value: value)
            return
        }
        // An empty component would produce a path the decoder cannot match,
        // and URL resolution removes the dot segments "." and "..".
        guard !["", ".", ".."].contains(value),
              let index = placeholderIndices[key]?.last,
              let encoded = value.addingPercentEncoding(withAllowedCharacters: .pathwayComponentAllowed) else {
            throw PathwayError.notEncodable(key: key, value: value)
        }

        placeholderIndices[key]?.removeLast()
        pattern[index] = encoded
    }

    /// Omits a query field, as an absent optional is. A placeholder and an
    /// array element cannot represent `nil`.
    func encodeNil(for key: any CodingKey?) throws {
        discardFailedArray()
        guard let key, placeholderIndices[key.stringValue] == nil, !isEncodingElement else {
            throw PathwayError.notEncodable(key: key?.stringValue, value: nil)
        }
    }

    /// Unlike a path component, a query value may be empty.
    private func appendQueryItem(key: String, value: String) throws {
        guard let name = key.addingPercentEncoding(withAllowedCharacters: .pathwayQueryAllowed),
              let encoded = value.addingPercentEncoding(withAllowedCharacters: .pathwayQueryAllowed) else {
            throw PathwayError.notEncodable(key: key, value: value)
        }
        queryItems.append("\(name)=\(encoded)")
    }

    /// Writes a value that is not a primitive under the current coding key.
    ///
    /// UUIDs, URLs, and dates use their string forms rather than their own
    /// Codable representations. A value that fails to encode, such as an array
    /// with an invalid element, leaves no query items behind.
    func encodeNested(_ value: some Encodable) throws {
        discardFailedArray()
        let queryItemCount = queryItems.count
        defer { failedArrayStart = nil }
        do {
            try encodeStringForm(value)
        } catch {
            queryItems = Array(queryItems.prefix(queryItemCount))
            throw error
        }
    }

    private func encodeStringForm(_ value: some Encodable) throws {
        if let value = value as? UUID {
            try value.uuidString.encode(to: self)
        } else if let value = value as? URL {
            try value.absoluteString.encode(to: self)
        } else if let value = value as? Date {
            guard let string = ISO8601DateFormatter.pathwayString(from: value) else {
                throw PathwayError.notEncodable(key: codingPath.last?.stringValue, value: "\(value.timeIntervalSince1970)")
            }
            try string.encode(to: self)
        } else {
            try value.encode(to: self)
        }
    }

    var result: String {
        get throws {
            guard !isUnsupported else {
                throw PathwayError.unsupported
            }
            let unfilled = placeholderIndices.flatMap { key, indices in indices.map { (index: $0, key: key) } }
            if let first = unfilled.min(by: { $0.index < $1.index }) {
                throw PathwayError.notEncodable(key: first.key, value: nil)
            }
            let query = queryItems.isEmpty ? "" : "?\(queryItems.joined(separator: "&"))"
            guard let fragmentIndex, !query.isEmpty else {
                return "/\(pattern.joined(separator: "/"))\(query)"
            }
            // A query after the "#" would be part of the fragment.
            let path = pattern[..<fragmentIndex].map { "\($0)/" }.joined()
            return "/\(path)\(query)\(pattern[fragmentIndex...].joined(separator: "/"))"
        }
    }

    init(pattern: String) {
        self.pattern = pattern.split(separator: "/").map { String($0) }
        fragmentIndex = self.pattern.firstIndex { $0.hasPrefix("#") }
        // Reverse order lets each encoded key consume its first remaining
        // placeholder in constant time without searching substituted values.
        for index in self.pattern.indices.reversed() {
            let component = self.pattern[index]
            if component.hasPrefix(":") {
                placeholderIndices[String(component.dropFirst()), default: []].append(index)
            } else if index == fragmentIndex {
                self.pattern[index] = "#" + Self.escapedLiteral(component.dropFirst())
            } else {
                self.pattern[index] = Self.escapedLiteral(component[...])
            }
        }
    }

    /// Literals are declared unescaped, as the matcher compares them.
    private static func escapedLiteral(_ literal: Substring) -> String {
        literal.addingPercentEncoding(withAllowedCharacters: .pathwayComponentAllowed) ?? String(literal)
    }

    func container<Key: CodingKey>(keyedBy _: Key.Type) -> KeyedEncodingContainer<Key> {
        if !codingPath.isEmpty {
            isUnsupported = true
        }
        return KeyedEncodingContainer(PathwayKeyedEncodingContainer(parent: self))
    }

    /// Only a query field can be an array, written as repeated query items.
    /// Arrays in placeholders, nested arrays, and top-level arrays are
    /// unsupported.
    func unkeyedContainer() -> any UnkeyedEncodingContainer {
        guard codingPath.count == 1, !isEncodingElement, let key = codingPath.last,
              placeholderIndices[key.stringValue] == nil else {
            isUnsupported = true
            return UnsupportedUnkeyedEncodingContainer(parent: self)
        }
        discardFailedArray()
        return PathwayUnkeyedEncodingContainer(parent: self, start: queryItems.count)
    }

    /// A field that writes another value after its array failed is replacing
    /// the array, whose earlier elements must not stay in the URL.
    private func discardFailedArray() {
        if !isEncodingElement, let failedArrayStart {
            queryItems = Array(queryItems.prefix(failedArrayStart))
            self.failedArrayStart = nil
        }
    }

    func singleValueContainer() -> any SingleValueEncodingContainer {
        PathwaySingleValueEncodingContainer(parent: self)
    }
}

private struct PathwaySingleValueEncodingContainer: SingleValueEncodingContainer {
    var codingPath: [any CodingKey] {
        parent.codingPath
    }

    private let parent: PathwayEncoderImpl

    init(parent: PathwayEncoderImpl) {
        self.parent = parent
    }

    private func rawEncode(_ value: some LosslessStringConvertible) throws {
        guard !parent.isUnsupported else {
            throw PathwayError.unsupported
        }
        guard let key = codingPath.last else {
            throw PathwayError.notFound(key: nil)
        }
        try parent.replace(key: key.stringValue, value: value.description)
    }

    func encodeNil() throws {
        try parent.encodeNil(for: codingPath.last)
    }

    func encode(_ value: Bool) throws {
        try rawEncode(value)
    }

    func encode(_ value: String) throws {
        try rawEncode(value)
    }

    func encode(_ value: Double) throws {
        try rawEncode(value)
    }

    func encode(_ value: Float) throws {
        try rawEncode(value)
    }

    func encode(_ value: Int) throws {
        try rawEncode(value)
    }

    func encode(_ value: Int8) throws {
        try rawEncode(value)
    }

    func encode(_ value: Int16) throws {
        try rawEncode(value)
    }

    func encode(_ value: Int32) throws {
        try rawEncode(value)
    }

    func encode(_ value: Int64) throws {
        try rawEncode(value)
    }

    func encode(_ value: UInt) throws {
        try rawEncode(value)
    }

    func encode(_ value: UInt8) throws {
        try rawEncode(value)
    }

    func encode(_ value: UInt16) throws {
        try rawEncode(value)
    }

    func encode(_ value: UInt32) throws {
        try rawEncode(value)
    }

    func encode(_ value: UInt64) throws {
        try rawEncode(value)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func encode(_ value: Int128) throws {
        try rawEncode(value)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func encode(_ value: UInt128) throws {
        try rawEncode(value)
    }

    func encode(_ value: some Encodable) throws {
        try parent.encodeNested(value)
    }
}

private struct PathwayKeyedEncodingContainer<Key: CodingKey>: KeyedEncodingContainerProtocol {
    var codingPath: [any CodingKey] {
        get {
            parent.codingPath
        }

        nonmutating set {
            parent.codingPath = newValue
        }
    }

    private let parent: PathwayEncoderImpl

    private func rawEncode(value: some LosslessStringConvertible, key: Key) throws {
        try parent.replace(key: key.stringValue, value: value.description)
    }

    init(parent: PathwayEncoderImpl) {
        self.parent = parent
    }

    func encodeNil(forKey key: Key) throws {
        try parent.encodeNil(for: key)
    }

    func encode(_ value: Bool, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: String, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: Double, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: Float, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: Int, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: Int8, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: Int16, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: Int32, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: Int64, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: UInt, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: UInt8, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: UInt16, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: UInt32, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: UInt64, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func encode(_ value: Int128, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func encode(_ value: UInt128, forKey key: Key) throws {
        try rawEncode(value: value, key: key)
    }

    func encode(_ value: some Encodable, forKey key: Key) throws {
        codingPath.append(key)
        defer { codingPath.removeLast() }

        try parent.encodeNested(value)
    }

    func nestedContainer<NestedKey: CodingKey>(keyedBy _: NestedKey.Type, forKey _: Key) -> KeyedEncodingContainer<NestedKey> {
        parent.isUnsupported = true
        return parent.container(keyedBy: NestedKey.self)
    }

    func nestedUnkeyedContainer(forKey _: Key) -> any UnkeyedEncodingContainer {
        parent.unkeyedContainer()
    }

    func superEncoder() -> any Encoder {
        parent.isUnsupported = true
        return parent
    }

    func superEncoder(forKey _: Key) -> any Encoder {
        parent.isUnsupported = true
        return parent
    }

}

private struct UnsupportedUnkeyedEncodingContainer: UnkeyedEncodingContainer {
    let parent: PathwayEncoderImpl
    var codingPath: [any CodingKey] {
        parent.codingPath
    }

    var count: Int {
        0
    }

    mutating func encodeNil() throws {
        throw PathwayError.unsupported
    }

    mutating func encode(_: some Encodable) throws {
        throw PathwayError.unsupported
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    mutating func encode(_: Int128) throws {
        throw PathwayError.unsupported
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    mutating func encode(_: UInt128) throws {
        throw PathwayError.unsupported
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy: NestedKey.Type) -> KeyedEncodingContainer<NestedKey> {
        parent.container(keyedBy: keyedBy)
    }

    mutating func nestedUnkeyedContainer() -> any UnkeyedEncodingContainer {
        self
    }

    mutating func superEncoder() -> any Encoder {
        parent
    }
}

/// Writes each element of a query field's array as a same-named query item.
private struct PathwayUnkeyedEncodingContainer: UnkeyedEncodingContainer {
    let parent: PathwayEncoderImpl

    /// Where the array's query items begin.
    let start: Int

    var codingPath: [any CodingKey] {
        parent.codingPath
    }

    private(set) var count = 0

    /// A query item cannot represent nil.
    mutating func encodeNil() throws {
        parent.failedArrayStart = start
        throw PathwayError.notEncodable(key: codingPath.last?.stringValue, value: nil)
    }

    mutating func encode(_ value: some Encodable) throws {
        try encodeElement(value)
    }

    /// The protocol's own 128-bit methods throw unless they are implemented.
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    mutating func encode(_ value: Int128) throws {
        try encodeElement(value)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    mutating func encode(_ value: UInt128) throws {
        try encodeElement(value)
    }

    private mutating func encodeElement(_ value: some Encodable) throws {
        parent.isEncodingElement = true
        defer { parent.isEncodingElement = false }
        do {
            try parent.encodeNested(value)
        } catch {
            parent.failedArrayStart = start
            throw error
        }
        count += 1
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy _: NestedKey.Type) -> KeyedEncodingContainer<NestedKey> {
        parent.isUnsupported = true
        return parent.container(keyedBy: NestedKey.self)
    }

    mutating func nestedUnkeyedContainer() -> any UnkeyedEncodingContainer {
        parent.isUnsupported = true
        return UnsupportedUnkeyedEncodingContainer(parent: parent)
    }

    mutating func superEncoder() -> any Encoder {
        parent.isUnsupported = true
        return parent
    }
}
