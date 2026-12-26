import Foundation
@testable import Pathways
import Testing

struct SingleValueContainerTests {
    enum IntValue: Int, Codable { case value = -1 }
    enum Int8Value: Int8, Codable { case value = -8 }
    enum Int16Value: Int16, Codable { case value = -16 }
    enum Int32Value: Int32, Codable { case value = -32 }
    enum Int64Value: Int64, Codable { case value = -64 }
    enum UIntValue: UInt, Codable { case value = 1 }
    enum UInt8Value: UInt8, Codable { case value = 8 }
    enum UInt16Value: UInt16, Codable { case value = 16 }
    enum UInt32Value: UInt32, Codable { case value = 32 }
    enum UInt64Value: UInt64, Codable { case value = 64 }
    enum FloatValue: Float, Codable { case value = 1.5 }
    enum DoubleValue: Double, Codable { case value = 2.5 }

    /// A wrapper whose Codable conformance uses a single-value container.
    struct Flag: Codable, Equatable {
        let isOn: Bool

        init(isOn: Bool) {
            self.isOn = isOn
        }

        init(from decoder: any Decoder) throws {
            isOn = try decoder.singleValueContainer().decode(Bool.self)
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(isOn)
        }
    }

    struct RawValueRoute: Pathway, Equatable {
        static let pattern = "/:int/:int8/:int16/:int32/:int64/:uint/:uint8/:uint16/:uint32/:uint64/:float/:double/:flag"

        var int = IntValue.value
        var int8 = Int8Value.value
        var int16 = Int16Value.value
        var int32 = Int32Value.value
        var int64 = Int64Value.value
        var uint = UIntValue.value
        var uint8 = UInt8Value.value
        var uint16 = UInt16Value.value
        var uint32 = UInt32Value.value
        var uint64 = UInt64Value.value
        var float = FloatValue.value
        var double = DoubleValue.value
        var flag = Flag(isOn: true)
    }

    @Test func `raw value enums round trip through single value containers`() throws {
        let path = try PathwayEncoder.shared.encode(RawValueRoute())
        #expect(path == "/-1/-8/-16/-32/-64/1/8/16/32/64/1.5/2.5/true")

        let url = try #require(URL(string: "https://localhost\(path)"))
        #expect(try PathwayDecoder.shared.decode(RawValueRoute.self, from: url) == RawValueRoute())
    }

    @Test func `raw value enums report their key when the value does not convert`() throws {
        let url = try #require(URL(string: "https://localhost/-1/-8/-16/-32/-64/1/8/16/32/64/1.5/2.5/maybe"))
        #expect(throws: PathwayError.notDecodable(key: "flag", value: "maybe")) {
            try PathwayDecoder.shared.decode(RawValueRoute.self, from: url)
        }
    }

    /// Decodes another Decodable value through its single-value container.
    struct WrappedTab: Decodable, Equatable {
        let tab: UInt8Value

        init(from decoder: any Decoder) throws {
            tab = try decoder.singleValueContainer().decode(UInt8Value.self)
        }
    }

    /// Reads `nil` through a single-value container.
    struct OptionalName: Decodable, Equatable {
        let name: String?

        init(from decoder: any Decoder) throws {
            let container = try decoder.singleValueContainer()
            name = container.decodeNil() ? nil : try container.decode(String.self)
        }
    }

    struct WrapperRoute: PathwayDecodable, Equatable {
        static let pattern = "/tabs/:tab/:name"
        let tab: WrappedTab
        let name: OptionalName
    }

    @Test func `single value wrappers decode nested values and never read nil`() throws {
        let url = try #require(URL(string: "https://localhost/tabs/8/ada"))
        let route = try PathwayDecoder.shared.decode(WrapperRoute.self, from: url)
        #expect(route.tab.tab == .value)
        #expect(route.name.name == "ada")
    }

    /// A route whose top-level value is a single value, which has no key.
    struct TopLevelSingleValueRoute: Pathway {
        static let pattern = "/single/:value"
        let value: Int

        init(value: Int) {
            self.value = value
        }

        init(from decoder: any Decoder) throws {
            value = try decoder.singleValueContainer().decode(Int.self)
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(value)
        }
    }

    @Test func `top level single values have no key`() throws {
        let url = try #require(URL(string: "https://localhost/single/1"))
        #expect(throws: PathwayError.notFound(key: nil)) {
            try PathwayDecoder.shared.decode(TopLevelSingleValueRoute.self, from: url)
        }
        #expect(throws: PathwayError.notFound(key: nil)) {
            try PathwayEncoder.shared.encode(TopLevelSingleValueRoute(value: 1))
        }
    }

    struct UnsupportedDecodingRoute: PathwayDecodable {
        static let pattern = "/unsupported/:value"

        enum Kind: String, CaseIterable, Decodable {
            case nested
            case nestedArray
            case superclass
            case keyedSuperclass
            case array
        }

        enum CodingKeys: String, CodingKey { case value }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            switch try container.decode(Kind.self, forKey: .value) {
                case .nested:
                    _ = try container.nestedContainer(keyedBy: CodingKeys.self, forKey: .value)
                case .nestedArray:
                    _ = try container.nestedUnkeyedContainer(forKey: .value)
                case .superclass:
                    _ = try container.superDecoder()
                case .keyedSuperclass:
                    _ = try container.superDecoder(forKey: .value)
                case .array:
                    _ = try decoder.unkeyedContainer()
            }
        }
    }

    @Test(arguments: UnsupportedDecodingRoute.Kind.allCases)
    func `unsupported decoding containers throw`(_ kind: UnsupportedDecodingRoute.Kind) throws {
        let url = try #require(URL(string: "https://localhost/unsupported/\(kind.rawValue)"))
        #expect(throws: PathwayError.unsupported) {
            try PathwayDecoder.shared.decode(UnsupportedDecodingRoute.self, from: url)
        }
    }

    struct TopLevelArrayRoute: PathwayEncodable {
        static let pattern = "/array"

        enum Kind: CaseIterable { case encodeNil, nestedArray }

        let kind: Kind

        func encode(to encoder: any Encoder) throws {
            var array = encoder.unkeyedContainer()
            #expect(array.count == 0)
            #expect(array.codingPath.isEmpty)
            switch kind {
                case .encodeNil:
                    try array.encodeNil()
                case .nestedArray:
                    var nested = array.nestedUnkeyedContainer()
                    try nested.encode(1)
            }
        }
    }

    @Test(arguments: TopLevelArrayRoute.Kind.allCases)
    func `top level arrays throw`(_ kind: TopLevelArrayRoute.Kind) {
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(TopLevelArrayRoute(kind: kind))
        }
    }

    @MainActor @Test func `synchronous call of an async handler throws`() {
        let handler = PathwayHandler<Void>.async { _, _ in .handled }
        let request = PathwayRequest(url: URL(fileURLWithPath: "/"), supportFragmentParams: false)
        #expect(throws: PathwayRouterError.asyncHandlerRequiresAsyncHandle) {
            try handler((), request)
        }
    }
}

struct SingleValueWrapperTests {
    /// A tagged identifier whose Codable conformance wraps a UUID.
    struct UserID: Codable, Equatable {
        let rawValue: UUID

        init(rawValue: UUID) {
            self.rawValue = rawValue
        }

        init(from decoder: any Decoder) throws {
            rawValue = try decoder.singleValueContainer().decode(UUID.self)
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(rawValue)
        }
    }

    /// A timestamp whose Codable conformance wraps a Date.
    struct Timestamp: Codable, Equatable {
        let date: Date

        init(date: Date) {
            self.date = date
        }

        init(from decoder: any Decoder) throws {
            date = try decoder.singleValueContainer().decode(Date.self)
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(date)
        }
    }

    struct WrappedRoute: Pathway, Equatable {
        static let pattern = "/users/:id"
        let id: UserID
        let since: Timestamp
    }

    @Test func `wrappers around UUID and date round trip`() throws {
        let id = try #require(UUID(uuidString: "E621E1F8-C36C-495A-93FC-0C247A3E6E5F"))
        let route = WrappedRoute(id: UserID(rawValue: id), since: Timestamp(date: Date(timeIntervalSince1970: 1_700_000_000)))

        let path = try PathwayEncoder.shared.encode(route)
        #expect(path == "/users/E621E1F8-C36C-495A-93FC-0C247A3E6E5F?since=2023-11-14T22:13:20Z")

        let url = try #require(URL(string: "https://localhost\(path)"))
        #expect(try PathwayDecoder.shared.decode(WrappedRoute.self, from: url) == route)
    }

    /// Delegates the whole route to another model through a single value.
    struct DelegatingRoute: PathwayDecodable {
        static let pattern = TestSingleFieldPathway.pattern
        let inner: TestSingleFieldPathway

        init(from decoder: any Decoder) throws {
            inner = try decoder.singleValueContainer().decode(TestSingleFieldPathway.self)
        }
    }

    @Test func `top level single values can delegate to another model`() throws {
        let url = try #require(URL(string: "https://localhost/user/5"))
        #expect(try PathwayDecoder.shared.decode(DelegatingRoute.self, from: url).inner.id == 5)
    }

    @Test func `malformed wrapped values name their key`() throws {
        let badID = try #require(URL(string: "https://localhost/users/nope?since=2023-11-14T22:13:20Z"))
        #expect(throws: PathwayError.notDecodable(key: "id", value: "nope")) {
            try PathwayDecoder.shared.decode(WrappedRoute.self, from: badID)
        }
        let badDate = try #require(URL(string: "https://localhost/users/E621E1F8-C36C-495A-93FC-0C247A3E6E5F?since=yesterday"))
        #expect(throws: PathwayError.notDecodable(key: "since", value: "yesterday")) {
            try PathwayDecoder.shared.decode(WrappedRoute.self, from: badDate)
        }
    }
}
