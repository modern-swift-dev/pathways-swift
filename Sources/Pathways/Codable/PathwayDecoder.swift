#if canImport(Combine)
    import Combine
#endif
import Foundation

/// Decodes URLs into flat ``PathwayPatternProvider`` values.
///
/// The decoder validates the URL path against the type's pattern before using
/// its placeholders to initialize the value. Coding keys that are not pattern
/// placeholders read the same-named query parameter instead.
///
/// - Important: Values must conform to both `Decodable` and
///   ``PathwayPatternProvider`` at runtime. Pathways supports only flat Codable
///   models.
public final class PathwayDecoder: Sendable {

    /// A shared decoder instance.
    public static let shared = PathwayDecoder()

    /// Creates a deep-link decoder.
    public init() {}

    /// Decodes a URL into a value of the requested type.
    ///
    /// - Parameters:
    ///   - type: The destination type, which must also conform to
    ///     ``PathwayPatternProvider``.
    ///   - from: The URL whose path and query should be decoded. It needs a
    ///     scheme but may omit the host, as in `myapp:///products/42`.
    /// - Returns: A value initialized from path components matched by `type`'s
    ///   pattern and from query parameters named by its other coding keys.
    /// - Throws: ``PathwayError/notDecodable(key:value:)`` when the type or a
    ///   path component cannot be decoded or the URL has no scheme,
    ///   ``PathwayError/notFound(key:)`` when a required coding key has no
    ///   placeholder value or query parameter, ``PathwayError/unsupported``
    ///   for nested models, for enums with associated values, and for arrays
    ///   other than query fields, or ``PathwayError/invalidURL`` when the URL path
    ///   does not match the pattern.
    public func decode<T: Decodable>(_ type: T.Type, from: URL) throws -> T {
        guard let decodableType = type as? any PathwayPatternProvider.Type else {
            throw PathwayError.notDecodable(key: nil, value: nil)
        }

        let parts = PathwayURLParts(url: from)

        // A computed pattern may change between two reads.
        let pattern = decodableType.pattern
        guard PathwayMatcher(pattern: pattern, matching: .prefix).matches(parts) else {
            throw PathwayError.invalidURL
        }

        guard from.scheme != nil else {
            throw PathwayError.notDecodable(key: nil, value: nil)
        }

        return try decodeMatched(type, from: parts, pattern: pattern, supportFragmentParams: false)
    }

    /// The router has already validated the pattern against these path
    /// components and admitted the URL's scheme and host, which may be absent.
    /// With fragment parameters, a fragment value wins over a same-named
    /// standard query value.
    func decodeMatched<T: Decodable>(_ type: T.Type, from parts: PathwayURLParts, pattern: String, supportFragmentParams: Bool) throws -> T {
        let decoder = PathwayDecoderImpl(
            pattern: pattern,
            components: parts.pathAndFragmentComponents,
            queryItems: parts.queryItems(supportFragmentParams: supportFragmentParams)
        )
        do {
            return try type.init(from: decoder)
        } catch let DecodingError.typeMismatch(mismatched, _) where mismatched == type {
            // How a synthesized enum with associated values, which nests a
            // keyed container, rejects the route's keys.
            throw PathwayError.unsupported
        }
    }
}

#if canImport(Combine)
    extension PathwayDecoder: TopLevelDecoder {
        /// The input type accepted by this top-level decoder.
        public typealias Input = URL
    }
#endif

/// Internal implementation of the decoder, that actually does the parsing, and validations
private final class PathwayDecoderImpl: Decoder {

    /// What a field's type last read from the URL.
    private enum LastRead {
        case nothing
        case array
        case missingValue
    }

    /// The coding path
    var codingPath: [any CodingKey] = []

    /// The User Info dictionary
    var userInfo: [CodingUserInfoKey: Any] = [:]

    /// Keep the first value for each placeholder, matching duplicate-key behavior.
    private let componentsByKey: [String: String]

    /// Query parameters for coding keys that are not placeholders.
    private let queryByKey: [String: String]

    /// Every value of each query parameter, in URL order, for array fields.
    private let queryValuesByKey: [String: [String]]

    /// The array element being decoded, which every key reads while set.
    var element: String?

    /// The last read of the absent field that `decodeMissing` is decoding.
    private var lastRead = LastRead.nothing

    func keys<Key: CodingKey>(_: Key.Type) -> [Key] {
        let placeholders = componentsByKey.keys.compactMap { Key(stringValue: $0) }
        let queryKeys = queryByKey.keys.compactMap { componentsByKey[$0] == nil ? Key(stringValue: $0) : nil }
        return placeholders + queryKeys
    }

    init(pattern: String, components: [String], queryItems: [URLQueryItem]) {
        var values: [String: String] = [:]
        for (index, component) in pattern.split(separator: "/").enumerated() where component.hasPrefix(":") {
            let key = String(component.dropFirst())
            if values[key] == nil, components.indices.contains(index) {
                values[key] = components[index]
            }
        }
        componentsByKey = values
        queryByKey = queryItems.asDictionary
        queryValuesByKey = queryItems.reduce(into: [:]) { result, item in
            result[item.name, default: []].append(item.value ?? "")
        }
    }

    func container<Key: CodingKey>(keyedBy _: Key.Type) throws -> KeyedDecodingContainer<Key> {
        // Only the route itself is keyed; a nested model would read top-level placeholders.
        guard codingPath.isEmpty else {
            throw PathwayError.unsupported
        }
        return KeyedDecodingContainer(PathwayKeyedDecodingContainer(parent: self))
    }

    /// Only a query field can be an array, read from every same-named query
    /// item. Arrays in placeholders, nested arrays, and top-level arrays are
    /// unsupported.
    func unkeyedContainer() throws -> any UnkeyedDecodingContainer {
        guard codingPath.count == 1, element == nil, let key = codingPath.last,
              componentsByKey[key.stringValue] == nil else {
            throw PathwayError.unsupported
        }
        lastRead = .array
        return PathwayUnkeyedDecodingContainer(parent: self, key: key, values: queryValuesByKey[key.stringValue] ?? [])
    }

    func singleValueContainer() throws -> any SingleValueDecodingContainer {
        PathwaySingleValueDecodingContainer(parent: self)
    }

    /// A method that can decode any lossless string convertible
    func rawDecode<T: LosslessStringConvertible>(for key: any CodingKey) throws -> T {
        let pathComponent = try component(for: key)
        guard let value = T(pathComponent) else {
            throw PathwayError.notDecodable(key: key.stringValue, value: pathComponent)
        }

        return value
    }

    /// Rejects a finite number too large for its type, which converts to
    /// infinity. The spellings of infinity itself contain no digits.
    func decodeFloatingPoint<T: BinaryFloatingPoint & LosslessStringConvertible>(for key: any CodingKey) throws -> T {
        let value: T = try rawDecode(for: key)
        if value.isInfinite {
            let text = try component(for: key)
            guard !text.contains(where: \.isNumber) else {
                throw PathwayError.notDecodable(key: key.stringValue, value: text)
            }
        }
        return value
    }

    /// Accepts `true` and `false` in any case, `1` and `0`, and a valueless
    /// flag such as `?debug`, which reads as `true`.
    func decodeBool(for key: any CodingKey) throws -> Bool {
        let value = try component(for: key)
        switch value.lowercased() {
            case "",
                 "1",
                 "true":
                return true
            case "0",
                 "false":
                return false
            default:
                throw PathwayError.notDecodable(key: key.stringValue, value: value)
        }
    }

    /// Reads a value that is not a primitive for a coding key.
    ///
    /// Dates and URLs use their string forms rather than their own Codable
    /// representations.
    func decodeNested<T: Decodable>(_ type: T.Type, for key: any CodingKey) throws -> T {
        if T.self == Date.self {
            let component = try component(for: key)
            guard let date = ISO8601DateFormatter.pathwayDate(from: component) as? T else {
                throw PathwayError.notDecodable(key: key.stringValue, value: component)
            }
            return date
        }
        if T.self == URL.self {
            let component = try component(for: key)
            // Some Foundation versions accept an empty URL string.
            guard !component.isEmpty, let url = URL(string: component) as? T else {
                throw PathwayError.notDecodable(key: key.stringValue, value: component)
            }
            return url
        }

        do {
            return try type.init(from: self)
        } catch is DecodingError {
            // Raw-value enums and UUIDs reject the component they read.
            throw PathwayError.notDecodable(key: key.stringValue, value: try? component(for: key))
        }
    }

    /// Decodes a field that is absent from the URL.
    ///
    /// Only an array may be absent, and it decodes as empty. A type that is
    /// unsupported whatever the URL holds throws `unsupported`. Any other type
    /// throws `notFound`, even one that catches the error and supplies a value
    /// of its own.
    func decodeMissing<T: Decodable>(_ type: T.Type, for key: any CodingKey) throws -> T {
        lastRead = .nothing
        do {
            let value = try decodeNested(type, for: key)
            if lastRead == .array {
                return value
            }
        } catch {
            if lastRead == .array || (lastRead == .nothing && error as? PathwayError == .unsupported) {
                throw error
            }
        }
        throw PathwayError.notFound(key: key.stringValue)
    }

    /// A placeholder's path component, which the matcher guarantees is not
    /// empty, or else the same-named query value, which may be empty.
    func component(for key: any CodingKey) throws -> String {
        if let element {
            return element
        }
        if let value = componentsByKey[key.stringValue] {
            return value
        }
        guard let value = queryByKey[key.stringValue] else {
            lastRead = .missingValue
            throw PathwayError.notFound(key: key.stringValue)
        }
        return value
    }

}

private struct PathwayKeyedDecodingContainer<Key: CodingKey>: KeyedDecodingContainerProtocol {
    var codingPath: [any CodingKey] {
        get {
            parent.codingPath
        }

        nonmutating set {
            parent.codingPath = newValue
        }
    }

    var allKeys: [Key] {
        parent.keys(Key.self)
    }

    private let parent: PathwayDecoderImpl

    init(parent: PathwayDecoderImpl) {
        self.parent = parent
    }

    func contains(_ key: Key) -> Bool {
        (try? parent.component(for: key)) != nil
    }

    func decodeNil(forKey key: Key) throws -> Bool {
        _ = try parent.component(for: key)
        return false
    }

    func decode(_: Bool.Type, forKey key: Key) throws -> Bool {
        try parent.decodeBool(for: key)
    }

    func decode(_: String.Type, forKey key: Key) throws -> String {
        try parent.rawDecode(for: key)
    }

    func decode(_: Double.Type, forKey key: Key) throws -> Double {
        try parent.decodeFloatingPoint(for: key)
    }

    func decode(_: Float.Type, forKey key: Key) throws -> Float {
        try parent.decodeFloatingPoint(for: key)
    }

    func decode(_: Int.Type, forKey key: Key) throws -> Int {
        try parent.rawDecode(for: key)
    }

    func decode(_: Int8.Type, forKey key: Key) throws -> Int8 {
        try parent.rawDecode(for: key)
    }

    func decode(_: Int16.Type, forKey key: Key) throws -> Int16 {
        try parent.rawDecode(for: key)
    }

    func decode(_: Int32.Type, forKey key: Key) throws -> Int32 {
        try parent.rawDecode(for: key)
    }

    func decode(_: Int64.Type, forKey key: Key) throws -> Int64 {
        try parent.rawDecode(for: key)
    }

    func decode(_: UInt.Type, forKey key: Key) throws -> UInt {
        try parent.rawDecode(for: key)
    }

    func decode(_: UInt8.Type, forKey key: Key) throws -> UInt8 {
        try parent.rawDecode(for: key)
    }

    func decode(_: UInt16.Type, forKey key: Key) throws -> UInt16 {
        try parent.rawDecode(for: key)
    }

    func decode(_: UInt32.Type, forKey key: Key) throws -> UInt32 {
        try parent.rawDecode(for: key)
    }

    func decode(_: UInt64.Type, forKey key: Key) throws -> UInt64 {
        try parent.rawDecode(for: key)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func decode(_: Int128.Type, forKey key: Key) throws -> Int128 {
        try parent.rawDecode(for: key)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func decode(_: UInt128.Type, forKey key: Key) throws -> UInt128 {
        try parent.rawDecode(for: key)
    }

    func decode<T: Decodable>(_ type: T.Type, forKey key: Key) throws -> T {
        codingPath.append(key)
        defer { codingPath.removeLast() }

        return try contains(key) ? parent.decodeNested(type, for: key) : parent.decodeMissing(type, for: key)
    }

    func nestedContainer<NestedKey: CodingKey>(keyedBy _: NestedKey.Type, forKey _: Key) throws -> KeyedDecodingContainer<NestedKey> {
        throw PathwayError.unsupported
    }

    func nestedUnkeyedContainer(forKey _: Key) throws -> any UnkeyedDecodingContainer {
        throw PathwayError.unsupported
    }

    func superDecoder() throws -> any Decoder {
        throw PathwayError.unsupported
    }

    func superDecoder(forKey _: Key) throws -> any Decoder {
        throw PathwayError.unsupported
    }
}

private struct PathwaySingleValueDecodingContainer: SingleValueDecodingContainer {

    var codingPath: [any CodingKey] {
        parent.codingPath
    }

    private let parent: PathwayDecoderImpl

    init(parent: PathwayDecoderImpl) {
        self.parent = parent
    }

    /// The key of the field this value belongs to; a top-level value has none.
    private func key() throws -> any CodingKey {
        guard let key = codingPath.last else {
            throw PathwayError.notFound(key: nil)
        }
        return key
    }

    private func rawDecode<T: LosslessStringConvertible>() throws -> T {
        try parent.rawDecode(for: key())
    }

    func decodeNil() -> Bool {
        false
    }

    func decode(_: Bool.Type) throws -> Bool {
        try parent.decodeBool(for: key())
    }

    func decode(_: String.Type) throws -> String {
        try rawDecode()
    }

    func decode(_: Double.Type) throws -> Double {
        try parent.decodeFloatingPoint(for: key())
    }

    func decode(_: Float.Type) throws -> Float {
        try parent.decodeFloatingPoint(for: key())
    }

    func decode(_: Int.Type) throws -> Int {
        try rawDecode()
    }

    func decode(_: Int8.Type) throws -> Int8 {
        try rawDecode()
    }

    func decode(_: Int16.Type) throws -> Int16 {
        try rawDecode()
    }

    func decode(_: Int32.Type) throws -> Int32 {
        try rawDecode()
    }

    func decode(_: Int64.Type) throws -> Int64 {
        try rawDecode()
    }

    func decode(_: UInt.Type) throws -> UInt {
        try rawDecode()
    }

    func decode(_: UInt8.Type) throws -> UInt8 {
        try rawDecode()
    }

    func decode(_: UInt16.Type) throws -> UInt16 {
        try rawDecode()
    }

    func decode(_: UInt32.Type) throws -> UInt32 {
        try rawDecode()
    }

    func decode(_: UInt64.Type) throws -> UInt64 {
        try rawDecode()
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func decode(_: Int128.Type) throws -> Int128 {
        try rawDecode()
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    func decode(_: UInt128.Type) throws -> UInt128 {
        try rawDecode()
    }

    func decode<T: Decodable>(_ type: T.Type) throws -> T {
        guard let key = codingPath.last else {
            return try type.init(from: parent)
        }
        return try parent.decodeNested(type, for: key)
    }
}

/// Decodes each value of a repeated query parameter through the decoder's
/// single-value handling, so elements support the same types as fields.
private struct PathwayUnkeyedDecodingContainer: UnkeyedDecodingContainer {
    var codingPath: [any CodingKey] {
        parent.codingPath
    }

    var count: Int? {
        values.count
    }

    var isAtEnd: Bool {
        currentIndex >= values.count
    }

    private(set) var currentIndex = 0

    private let parent: PathwayDecoderImpl
    private let key: any CodingKey
    private let values: [String]

    init(parent: PathwayDecoderImpl, key: any CodingKey, values: [String]) {
        self.parent = parent
        self.key = key
        self.values = values
    }

    /// A query value is never `nil`; a valueless item is an empty string.
    func decodeNil() -> Bool {
        false
    }

    mutating func decode<T: Decodable>(_ type: T.Type) throws -> T {
        try decodeElement(type)
    }

    /// The protocol's own 128-bit methods throw unless they are implemented.
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    mutating func decode(_ type: Int128.Type) throws -> Int128 {
        try decodeElement(type)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    mutating func decode(_ type: UInt128.Type) throws -> UInt128 {
        try decodeElement(type)
    }

    private mutating func decodeElement<T: Decodable>(_ type: T.Type) throws -> T {
        guard !isAtEnd else {
            throw PathwayError.notFound(key: key.stringValue)
        }
        parent.element = values[currentIndex]
        defer { parent.element = nil }
        let value = try parent.decodeNested(type, for: key)
        currentIndex += 1
        return value
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy _: NestedKey.Type) throws -> KeyedDecodingContainer<NestedKey> {
        throw PathwayError.unsupported
    }

    mutating func nestedUnkeyedContainer() throws -> any UnkeyedDecodingContainer {
        throw PathwayError.unsupported
    }

    mutating func superDecoder() throws -> any Decoder {
        throw PathwayError.unsupported
    }
}
