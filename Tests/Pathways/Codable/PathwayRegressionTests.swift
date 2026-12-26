import Foundation
import Pathways
import Testing

struct PathwayRegressionTests {

    private struct DateRoute: Pathway {
        static let pattern = "/date/:date"
        let date: Date
    }

    @Test func `invalid date throws and valid date decodes`() throws {
        let invalid = try #require(URL(string: "https://localhost/date/garbage"))
        #expect(throws: PathwayError.notDecodable(key: "date", value: "garbage")) {
            try PathwayDecoder.shared.decode(DateRoute.self, from: invalid)
        }
        let valid = try #require(URL(string: "https://localhost/date/2026-09-04T12:00:00Z"))
        let date = try PathwayDecoder.shared.decode(DateRoute.self, from: valid).date
        #expect(date.timeIntervalSince1970 == 1_788_523_200)
    }

    @Test func `fractional dates round trip through routes`() throws {
        let date = Date(timeIntervalSince1970: 1.5)
        let path = try PathwayEncoder.shared.encode(DateRoute(date: date))
        #expect(path == "/date/1970-01-01T00:00:01.500Z")
        let url = try #require(URL(string: "https://localhost" + path))
        #expect(try PathwayDecoder.shared.decode(DateRoute.self, from: url).date == date)
    }

    @Test(arguments: [Double.nan, .infinity, -.infinity, .greatestFiniteMagnitude, 1e30, 253_402_300_800, -62_167_219_201])
    func `dates without a four digit year throw`(_ interval: Double) {
        #expect(throws: PathwayError.notEncodable(key: "date", value: "\(interval)")) {
            try PathwayEncoder.shared.encode(DateRoute(date: Date(timeIntervalSince1970: interval)))
        }
    }

    @Test(arguments: [Date.distantPast, .distantFuture, Date(timeIntervalSince1970: 253_402_300_799), Date(timeIntervalSince1970: -62_167_219_200)])
    func `dates at the edges round trip`(_ date: Date) throws {
        let url = try #require(try URL(string: "https://localhost" + PathwayEncoder.shared.encode(DateRoute(date: date))))
        #expect(try PathwayDecoder.shared.decode(DateRoute.self, from: url).date == date)
    }

    private struct StringRoute: Pathway {
        static let pattern = "/user/:id"
        let id: String
    }

    @Test(arguments: ["?", "??", "?token=abc"])
    @MainActor func `empty fragment routes do not crash`(_ fragment: String) throws {
        let url = try #require(URL(string: "https://localhost/user/123#" + fragment))
        #expect(try PathwayDecoder.shared.decode(StringRoute.self, from: url).id == "123")

        var typed = PathwayRouter()
        typed.register(host: "localhost", StringRoute.self, matching: .exact) { route, _ in
            #expect(route.id == "123")
        }
        #expect(try typed.handle(url))

        var path = PathwayRouter()
        path.register(host: "localhost", path: "/user/123", matching: .exact) { _ in }
        #expect(try path.handle(url))
    }

    private struct LiteralRoute: Pathway {
        static let pattern = "/file[/:id"
        let id: String
    }

    private struct DotRoute: Pathway {
        static let pattern = "/v1.0/:id"
        let id: String
    }

    @Test(arguments: [PathwayMatchPolicy.prefix, .exact])
    @MainActor func `regex metacharacters are literal`(_ matching: PathwayMatchPolicy) throws {
        let bracket = try #require(URL(string: "https://localhost/file%5B/123"))
        #expect(try PathwayDecoder.shared.decode(LiteralRoute.self, from: bracket).id == "123")
        var router = PathwayRouter()
        router.register(host: "localhost", LiteralRoute.self, matching: matching) { route, _ in
            #expect(route.id == "123")
        }
        #expect(try router.handle(bracket))

        router.register(host: "localhost", DotRoute.self, matching: matching) { _, _ in }
        let dot = try #require(URL(string: "https://localhost/v1.0/123"))
        let impostor = try #require(URL(string: "https://localhost/v1X0/123"))
        #expect(try router.handle(dot))
        #expect(try router.handle(impostor) == false)
        #expect(throws: PathwayError.invalidURL) {
            try PathwayDecoder.shared.decode(DotRoute.self, from: impostor)
        }
    }

    private struct FragmentRoute: Pathway {
        static let pattern = "/callback/#complete/:id"
        let id: String
    }

    private struct EscapedLiteralRoute: Pathway {
        static let pattern = "/my products/100%/what?/a#b/:id"
        let id: Int
    }

    private struct EscapedFragmentRoute: Pathway {
        static let pattern = "/callback/#all done?/#2/:id"
        let id: String
    }

    @Test func `literal components are escaped and round trip`() throws {
        let base = try #require(URL(string: "https://localhost"))
        let route = EscapedLiteralRoute(id: 7)
        #expect(try PathwayEncoder.shared.encode(route) == "/my%20products/100%25/what%3F/a%23b/7")
        let url = try PathwayEncoder.shared.encode(route, relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(EscapedLiteralRoute.self, from: url).id == 7)

        let fragment = EscapedFragmentRoute(id: "a/b")
        #expect(try PathwayEncoder.shared.encode(fragment) == "/callback/#all%20done%3F/%232/a%2Fb")
        let fragmentURL = try PathwayEncoder.shared.encode(fragment, relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(EscapedFragmentRoute.self, from: fragmentURL).id == "a/b")
    }

    @Test(arguments: ["/user//type/a", "/user/1/type/", "/user/1/type"]) func `missing components throw`(_ path: String) throws {
        let url = try #require(URL(string: "https://localhost" + path))
        #expect(throws: (any Error).self) {
            try PathwayDecoder.shared.decode(TestMultiFieldPathway.self, from: url)
        }
    }

    @Test(arguments: [PathwayMatchPolicy.prefix, .exact])
    @MainActor func `typed fragment preserves values and parameters`(_ matching: PathwayMatchPolicy) throws {
        let url = try #require(URL(string: "https://localhost/callback#complete/a%2Fb%3Fc%23d?token=x%26y%3Dz"))
        #expect(try PathwayDecoder.shared.decode(FragmentRoute.self, from: url).id == "a/b?c#d")
        var router = PathwayRouter()
        var received: String?
        router.register(host: "localhost", FragmentRoute.self, matching: matching, supportFragmentParams: true) { route, parameters in
            received = route.id
            #expect(parameters == ["token": "x&y=z"])
        }
        #expect(try router.handle(url))
        #expect(received == "a/b?c#d")
    }

    @Test(arguments: ["a/b", "a?b", "a#b", "a%20b", "hello world", "é/你好", "a&b=c", "...", "a..b", "../a"])
    @MainActor func `string round trips preserve component boundaries`(_ value: String) throws {
        let base = try #require(URL(string: "https://localhost"))
        let url = try PathwayEncoder.shared.encode(StringRoute(id: value), relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(StringRoute.self, from: url).id == value)

        var received: String?
        var router = PathwayRouter()
        router.register(host: "localhost", StringRoute.self, matching: .exact) { route, _ in
            received = route.id
        }
        #expect(try router.handle(url))
        #expect(received == value)
    }

    @Test(arguments: [".", ".."]) func `dot segments cannot fill a placeholder`(_ value: String) throws {
        let base = try #require(URL(string: "https://localhost"))
        #expect(throws: PathwayError.notEncodable(key: "id", value: value)) {
            try PathwayEncoder.shared.encode(StringRoute(id: value))
        }
        #expect(throws: PathwayError.notEncodable(key: "id", value: value)) {
            try PathwayEncoder.shared.encode(StringRoute(id: value), relativeTo: base)
        }
    }

    @Test func `slash is encoded inside a placeholder`() throws {
        #expect(try PathwayEncoder.shared.encode(StringRoute(id: "a/b")) == "/user/a%2Fb")
    }

    private struct CodingPathValue: Decodable, Sendable {
        let path: [String]
        let value: String

        init(from decoder: any Decoder) throws {
            path = decoder.codingPath.map(\.stringValue)
            value = try decoder.singleValueContainer().decode(String.self)
        }
    }

    private struct InspectedRoute: PathwayDecodable {
        static let pattern = "/user/:identifier/:second"
        let first: CodingPathValue
        let second: CodingPathValue

        enum CodingKeys: String, CodingKey {
            case id
            case identifier
            case second
            case absent
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            #expect(Set(container.allKeys.map(\.stringValue)) == ["identifier", "second"])
            #expect(container.contains(.identifier))
            #expect(container.contains(.id) == false)
            #expect(container.contains(.absent) == false)
            #expect(try container.decodeIfPresent(String.self, forKey: .absent) == nil)
            #expect(throws: PathwayError.notDecodable(key: "identifier", value: "first")) {
                try container.decode(Int.self, forKey: .identifier)
            }
            #expect(container.codingPath.isEmpty)
            first = try container.decode(CodingPathValue.self, forKey: .identifier)
            second = try container.decode(CodingPathValue.self, forKey: .second)
            #expect(try container.decodeIfPresent(String.self, forKey: .identifier) == "first")
            #expect(container.codingPath.isEmpty)
            #expect(decoder.codingPath.isEmpty)
        }
    }

    @Test func `keyed decoder reports keys and restores coding paths`() throws {
        let url = try #require(URL(string: "https://localhost/user/first/second"))
        let route = try PathwayDecoder.shared.decode(InspectedRoute.self, from: url)
        #expect(route.first.path == ["identifier"])
        #expect(route.first.value == "first")
        #expect(route.second.path == ["second"])
        #expect(route.second.value == "second")
    }

    private struct Inner: Codable, Sendable {
        let id: String
    }

    private struct NestedRoute: Pathway {
        static let pattern = "/nested/:id"
        let inner: Inner
    }

    /// Foundation encodes a decimal as a nested model.
    private struct DecimalRoute: Pathway {
        static let pattern = "/price/:amount"
        let amount: Decimal
    }

    @Test func `nested models are unsupported for decoding and encoding`() throws {
        let url = try #require(URL(string: "https://localhost/nested/abc"))
        #expect(throws: PathwayError.unsupported) {
            try PathwayDecoder.shared.decode(NestedRoute.self, from: url)
        }
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(NestedRoute(inner: Inner(id: "abc")))
        }
        let price = try #require(URL(string: "https://localhost/price/1.5"))
        #expect(throws: PathwayError.unsupported) {
            try PathwayDecoder.shared.decode(DecimalRoute.self, from: price)
        }
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(DecimalRoute(amount: 1.5))
        }
    }
}
