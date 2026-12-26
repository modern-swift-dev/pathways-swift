import Foundation
import Pathways
import Testing

struct EncoderOptimizationTests {
    private struct InspectedValue: Encodable {
        let expectedKey: String

        func encode(to encoder: any Encoder) throws {
            #expect(encoder.codingPath.map(\.stringValue) == [expectedKey])
            var container = encoder.singleValueContainer()
            try container.encode(expectedKey)
        }
    }

    private struct InspectedRoute: PathwayEncodable {
        static let pattern = "/:number/:first/:second"

        enum CodingKeys: String, CodingKey {
            case number
            case first
            case second
            case missing
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(42, forKey: .number)
            #expect(container.codingPath.isEmpty)
            try container.encode(InspectedValue(expectedKey: "first"), forKey: .first)
            #expect(container.codingPath.isEmpty)
            #expect(throws: PathwayError.notEncodable(key: "number", value: "number")) {
                try container.encode(InspectedValue(expectedKey: "number"), forKey: .number)
            }
            #expect(container.codingPath.isEmpty)
            try container.encode(InspectedValue(expectedKey: "missing"), forKey: .missing)
            #expect(container.codingPath.isEmpty)
            try container.encode(InspectedValue(expectedKey: "second"), forKey: .second)
            #expect(encoder.codingPath.isEmpty)
        }
    }

    @Test func `siblings and errors do not accumulate coding paths`() throws {
        #expect(try PathwayEncoder.shared.encode(InspectedRoute()) == "/42/first/second?missing=missing")
    }

    private struct PlaceholderValueRoute: PathwayEncodable {
        static let pattern = "/:first/:second"
        let first = ":second"
        let second = "value"
    }

    @Test func `encoded values are not treated as placeholders`() throws {
        #expect(try PathwayEncoder.shared.encode(PlaceholderValueRoute()) == "/:second/value")
    }

    private struct RepeatedPlaceholderRoute: PathwayEncodable {
        static let pattern = "/:value/:value"

        enum CodingKeys: String, CodingKey {
            case value
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(1, forKey: .value)
            try container.encode(2, forKey: .value)
            #expect(throws: PathwayError.notEncodable(key: "value", value: "3")) {
                try container.encode(3, forKey: .value)
            }
        }
    }

    @Test func `repeated placeholders are consumed in pattern order`() throws {
        #expect(try PathwayEncoder.shared.encode(RepeatedPlaceholderRoute()) == "/1/2")
    }

    private struct OptionalRoute: PathwayEncodable {
        static let pattern = "/users/:id"
        let id: String?
    }

    @Test func `omitted optional placeholder throws for both encoding overloads`() throws {
        let route = OptionalRoute(id: nil)
        let base = try #require(URL(string: "https://localhost"))
        #expect(throws: PathwayError.notEncodable(key: "id", value: nil)) {
            try PathwayEncoder.shared.encode(route)
        }
        #expect(throws: PathwayError.notEncodable(key: "id", value: nil)) {
            try PathwayEncoder.shared.encode(route, relativeTo: base)
        }
    }

    @Test(arguments: ["123", ":id"]) func `supplied optional placeholder still encodes`(_ id: String) throws {
        #expect(try PathwayEncoder.shared.encode(OptionalRoute(id: id)) == "/users/\(id)")
    }

    private struct PartiallyFilledRoute: PathwayEncodable {
        static let pattern = "/:value/:value"
        let value = "first"
    }

    @Test func `every repeated placeholder must be filled`() throws {
        #expect(throws: PathwayError.notEncodable(key: "value", value: nil)) {
            try PathwayEncoder.shared.encode(PartiallyFilledRoute())
        }
    }

    private struct MissingKeyRoute: PathwayEncodable {
        static let pattern = "/users/:id"
    }

    private struct LiteralRoute: PathwayEncodable {
        static let pattern = "/users"
    }

    @Test func `missing key throws but literal only pattern encodes`() throws {
        #expect(throws: PathwayError.notEncodable(key: "id", value: nil)) {
            try PathwayEncoder.shared.encode(MissingKeyRoute())
        }
        #expect(try PathwayEncoder.shared.encode(LiteralRoute()) == "/users")
    }

    private struct ArrayRoute: PathwayEncodable {
        static let pattern = "/:values"
        let values: [Int]
    }

    @Test(arguments: [[], [1, 2]]) func `arrays throw instead of crashing`(_ values: [Int]) throws {
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(ArrayRoute(values: values))
        }
    }

    private struct UnsupportedRoute: PathwayEncodable {
        static let pattern = "/:value"
        let kind: Kind

        enum Kind: CaseIterable { case nested, nestedArray, superclass, keyedSuperclass, arrayNested, arraySuperclass }
        enum CodingKeys: String, CodingKey { case value }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            switch kind {
                case .nested:
                    var nested = container.nestedContainer(keyedBy: CodingKeys.self, forKey: .value)
                    try nested.encode(1, forKey: .value)
                case .nestedArray:
                    var nested = container.nestedUnkeyedContainer(forKey: .value)
                    try nested.encode(1)
                case .superclass:
                    var nested = container.superEncoder().singleValueContainer()
                    try nested.encode(1)
                case .keyedSuperclass:
                    var nested = container.superEncoder(forKey: .value).singleValueContainer()
                    try nested.encode(1)
                case .arrayNested:
                    var array = encoder.unkeyedContainer()
                    var nested = array.nestedContainer(keyedBy: CodingKeys.self)
                    try nested.encode(1, forKey: .value)
                case .arraySuperclass:
                    var array = encoder.unkeyedContainer()
                    _ = array.superEncoder()
            }
        }
    }

    @Test(arguments: UnsupportedRoute.Kind.allCases) private func `unsupported containers throw instead of crashing`(_ kind: UnsupportedRoute.Kind) throws {
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(UnsupportedRoute(kind: kind))
        }
    }

    private struct NameRoute: Pathway {
        static let pattern = "/names/:name"
        let name: String
    }

    @Test func `empty values throw because they cannot be decoded`() throws {
        #expect(throws: PathwayError.notEncodable(key: "name", value: "")) {
            try PathwayEncoder.shared.encode(NameRoute(name: ""))
        }
        #expect(throws: PathwayError.invalidURL) {
            try PathwayDecoder.shared.decode(NameRoute.self, from: #require(URL(string: "https://localhost/names/")))
        }
    }

    private struct NilValue: Encodable {
        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encodeNil()
        }
    }

    private struct NilRoute: PathwayEncodable {
        static let pattern = "/users/:id"
        let singleValue: Bool

        enum CodingKeys: String, CodingKey {
            case id
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            if singleValue {
                try container.encode(NilValue(), forKey: .id)
            } else {
                try container.encodeNil(forKey: .id)
            }
        }
    }

    @Test(arguments: [false, true]) func `explicit nil throws instead of encoding text`(singleValue: Bool) throws {
        #expect(throws: PathwayError.notEncodable(key: "id", value: nil)) {
            try PathwayEncoder.shared.encode(NilRoute(singleValue: singleValue))
        }
    }
}
