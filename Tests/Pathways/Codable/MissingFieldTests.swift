import Foundation
import Pathways
import Testing

/// A missing required field throws `notFound`, even when the field's type
/// catches decoding errors itself.
@MainActor struct MissingFieldTests {
    enum Status: String, Decodable {
        case active
        case unknown

        init(from decoder: any Decoder) throws {
            self = try Self(rawValue: decoder.singleValueContainer().decode(String.self)) ?? .unknown
        }
    }

    enum LenientStatus: String, Decodable {
        case active
        case unknown

        init(from decoder: any Decoder) throws {
            let value = try? decoder.singleValueContainer().decode(String.self)
            self = value.flatMap(Self.init) ?? .unknown
        }
    }

    @propertyWrapper struct Lossy: Decodable {
        var wrappedValue: Int?

        init(from decoder: any Decoder) throws {
            wrappedValue = try? decoder.singleValueContainer().decode(Int.self)
        }
    }

    enum NumberOrText: Decodable, Equatable {
        case number(Int)
        case text(String)

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let number = try? container.decode(Int.self) {
                self = .number(number)
            } else if let text = try? container.decode(String.self) {
                self = .text(text)
            } else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Neither a number nor text")
            }
        }
    }

    /// Tries an array before a single value.
    struct ArrayOrText: Decodable {
        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            if let list = try? container.decode([String].self), !list.isEmpty {
                return
            }
            guard (try? container.decode(String.self)) != nil else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Neither a list nor text")
            }
        }
    }

    /// Reads only the first element of an array.
    struct FirstElement: Decodable {
        let value: String

        init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            value = try container.decode(String.self)
        }
    }

    /// Reads elements until one fails, without checking for the end.
    struct DrainedArray: Decodable {
        var values: [Int] = []

        init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            while let value = try? container.decode(Int.self) {
                values.append(value)
            }
        }
    }

    /// Tries text before an object, which a field cannot be.
    struct TextOrObject: Decodable {
        struct Object: Decodable {
            let name: String
        }

        let name: String

        init(from decoder: any Decoder) throws {
            if let text = try? decoder.singleValueContainer().decode(String.self) {
                name = text
            } else {
                name = try Object(from: decoder).name
            }
        }
    }

    /// Accepts one value or several.
    struct OneOrMany: Decodable {
        let values: [Int]

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            values = try (try? container.decode(Int.self)).map { [$0] } ?? container.decode([Int].self)
        }
    }

    struct Field<Value: Decodable & Sendable>: PathwayDecodable {
        static var pattern: String {
            "/items"
        }

        let field: Value
    }

    struct LossyRoute: PathwayDecodable {
        static let pattern = "/items"
        @Lossy var field: Int?
    }

    private func url(_ query: String = "") throws -> URL {
        try #require(URL(string: "https://example.com/items" + query))
    }

    private func expectNotFound(_ type: (some PathwayDecodable).Type) {
        #expect(throws: PathwayError.notFound(key: "field")) {
            try PathwayDecoder.shared.decode(type, from: url("?other=1"))
        }
    }

    @Test func `types that catch the inner error still report the missing key`() {
        expectNotFound(Field<Status>.self)
        expectNotFound(Field<LenientStatus>.self)
        expectNotFound(LossyRoute.self)
        expectNotFound(Field<NumberOrText>.self)
        expectNotFound(Field<ArrayOrText>.self)
        expectNotFound(Field<FirstElement>.self)
        expectNotFound(Field<TextOrObject>.self)
    }

    @Test func `present but invalid values use the type's own fallback`() throws {
        let decoder = PathwayDecoder.shared
        #expect(try decoder.decode(Field<Status>.self, from: url("?field=other")).field == .unknown)
        #expect(try decoder.decode(Field<LenientStatus>.self, from: url("?field=other")).field == .unknown)
        #expect(try decoder.decode(LossyRoute.self, from: url("?field=abc")).field == nil)
        #expect(try decoder.decode(LossyRoute.self, from: url("?field=7")).field == 7)
        #expect(try decoder.decode(Field<NumberOrText>.self, from: url("?field=abc")).field == .text("abc"))
        #expect(try decoder.decode(Field<NumberOrText>.self, from: url("?field")).field == .text(""))
        #expect(try decoder.decode(Field<TextOrObject>.self, from: url("?field=a")).field.name == "a")
    }

    struct OptionalRoute: PathwayDecodable {
        static let pattern = "/items"
        let field: LenientStatus?
        let tags: [Int]?
    }

    @Test func `missing arrays are empty and missing optionals are nil`() throws {
        #expect(try PathwayDecoder.shared.decode(Field<[Int]>.self, from: url()).field.isEmpty)
        #expect(try PathwayDecoder.shared.decode(Field<Set<LenientStatus>>.self, from: url()).field.isEmpty)
        #expect(try PathwayDecoder.shared.decode(Field<OneOrMany>.self, from: url()).field.values.isEmpty)
        #expect(try PathwayDecoder.shared.decode(Field<DrainedArray>.self, from: url()).field.values.isEmpty)
        let route = try PathwayDecoder.shared.decode(OptionalRoute.self, from: url())
        #expect(route.field == nil)
        #expect(route.tags == nil)
    }

    /// Falls back to another field of the route.
    struct FallbackRoute: PathwayDecodable {
        static let pattern = "/items"
        let status: LenientStatus
        let name: String

        enum CodingKeys: CodingKey { case status, name }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            status = (try? container.decode(LenientStatus.self, forKey: .status)) ?? .unknown
            name = try container.decode(String.self, forKey: .name)
        }
    }

    @Test func `a model can still catch a missing field itself`() throws {
        let route = try PathwayDecoder.shared.decode(FallbackRoute.self, from: url("?name=a"))
        #expect(route.status == .unknown)
        #expect(route.name == "a")
    }

    enum EnumRoute: Pathway {
        static let pattern = "/items"
        case product(id: Int)
        case settings
    }

    @Test(arguments: ["", "?product=1", "?product=1&settings=2"])
    func `a top level enum with associated values is unsupported`(_ query: String) {
        #expect(throws: PathwayError.unsupported) {
            try PathwayDecoder.shared.decode(EnumRoute.self, from: url(query))
        }
        #expect(throws: PathwayError.unsupported) {
            var router = PathwayRouter()
            router.register(host: "example.com", EnumRoute.self) { _, _ in .handled }
            _ = try router.handle(url(query))
        }
    }

    struct ModelError: Error {}

    struct ThrowingValue: Decodable {
        init(from _: any Decoder) throws {
            throw ModelError()
        }
    }

    struct ThrowingRoute: PathwayDecodable {
        static let pattern = "/items"

        init(from _: any Decoder) throws {
            throw ModelError()
        }
    }

    struct MismatchRoute: PathwayDecodable {
        static let pattern = "/items"

        init(from _: any Decoder) throws {
            throw DecodingError.typeMismatch(Int.self, .init(codingPath: [], debugDescription: "Own check"))
        }
    }

    @Test func `errors thrown by a model's own initializer pass through`() {
        #expect(throws: DecodingError.self) {
            try PathwayDecoder.shared.decode(MismatchRoute.self, from: url())
        }
        #expect(throws: ModelError.self) {
            try PathwayDecoder.shared.decode(ThrowingRoute.self, from: url())
        }
        #expect(throws: ModelError.self) {
            try PathwayDecoder.shared.decode(Field<ThrowingValue>.self, from: url("?field=1"))
        }
    }
}
