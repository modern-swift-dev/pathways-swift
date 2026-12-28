import Foundation
import Pathways
import Testing

/// Values that only start like a date, or that overflow their floating-point
/// type, are malformed wherever they appear in a URL.
struct MalformedValueTests {
    struct PlaceholderRoute<Value: Codable & Sendable>: Pathway {
        static var pattern: String {
            "/values/:value"
        }

        let value: Value
    }

    struct QueryRoute<Value: Codable & Sendable>: Pathway {
        static var pattern: String {
            "/values"
        }

        let value: Value
    }

    private func urls(for text: String) throws -> (path: URL, query: URL) {
        let component = try #require(text.addingPercentEncoding(withAllowedCharacters: .alphanumerics))
        let path = try #require(URL(string: "https://example.com/values/\(component)"))
        let query = try #require(URL(string: "https://example.com/values?value=\(component)"))
        return (path, query)
    }

    /// Decodes the value as a placeholder, a query field, and an array element.
    private func decode<Value: Codable & Sendable>(_: Value.Type, from text: String) throws -> [Value] {
        let (path, query) = try urls(for: text)
        return try [
            PathwayDecoder.shared.decode(PlaceholderRoute<Value>.self, from: path).value,
            PathwayDecoder.shared.decode(QueryRoute<Value>.self, from: query).value
        ] + PathwayDecoder.shared.decode(QueryRoute<[Value]>.self, from: query).value
    }

    private func expectNotDecodable<Value: Codable & Sendable>(_: Value.Type, from text: String) throws {
        let error = PathwayError.notDecodable(key: "value", value: text)
        let (path, query) = try urls(for: text)
        #expect(throws: error) { try PathwayDecoder.shared.decode(PlaceholderRoute<Value>.self, from: path) }
        #expect(throws: error) { try PathwayDecoder.shared.decode(QueryRoute<Value>.self, from: query) }
        #expect(throws: error) { try PathwayDecoder.shared.decode(QueryRoute<[Value]>.self, from: query) }
    }

    @Test(arguments: [
        "2023-11-14T22:13:20Zgarbage",
        "2023-11-14T22:13:20Z ",
        "2023-11-14T22:13:20.123Z0",
        "2023-11-14T22:13:20+01:00x",
        "2023-11-14T22:13:20.123-0530Z",
        "2023-11-14T22:13:20Z/2023-11-15T22:13:20Z"
    ])
    func `dates with trailing characters are rejected`(_ text: String) throws {
        try expectNotDecodable(Date.self, from: text)
    }

    @Test(arguments: [
        ("2023-11-14T22:13:20Z", 1_700_000_000),
        ("2023-11-14T22:13:20.5Z", 1_700_000_000.5),
        ("2023-11-14T22:13:20.123Z", 1_700_000_000.123),
        ("2023-11-14T23:13:20+01:00", 1_700_000_000),
        ("2023-11-14T23:13:20+0100", 1_700_000_000),
        ("2023-11-14T23:13:20+01", 1_700_000_000),
        ("2023-11-14T16:43:20.5-05:30", 1_700_000_000.5)
    ])
    func `every date form still decodes`(text: String, interval: Double) throws {
        for date in try decode(Date.self, from: text) {
            #expect(abs(date.timeIntervalSince1970 - interval) < 0.000_5)
        }
    }

    @Test(arguments: ["1e400", "-1e400", "0x1p5000"])
    func `numbers too large for a Double are rejected`(_ text: String) throws {
        try expectNotDecodable(Double.self, from: text)
        try expectNotDecodable(Float.self, from: text)
    }

    @Test func `numbers too large for a Float are rejected`() throws {
        try expectNotDecodable(Float.self, from: "1e40")
        #expect(try decode(Double.self, from: "1e40") == [1e40, 1e40, 1e40])
    }

    @Test(arguments: [Double.infinity, -.infinity, .greatestFiniteMagnitude, .leastNonzeroMagnitude])
    func `encoded extreme numbers round trip`(_ value: Double) throws {
        let base = try #require(URL(string: "https://example.com"))
        let path = try PathwayEncoder.shared.encode(PlaceholderRoute(value: value), relativeTo: base)
        let query = try PathwayEncoder.shared.encode(QueryRoute(value: [value, value]), relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(PlaceholderRoute<Double>.self, from: path).value == value)
        #expect(try PathwayDecoder.shared.decode(QueryRoute<[Double]>.self, from: query).value == [value, value])
    }

    @Test func `encoded not a number values round trip`() throws {
        let base = try #require(URL(string: "https://example.com"))
        let url = try PathwayEncoder.shared.encode(PlaceholderRoute(value: Float.nan), relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(PlaceholderRoute<Float>.self, from: url).value.isNaN)
        let infinite = try PathwayEncoder.shared.encode(QueryRoute(value: -Float.infinity), relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(QueryRoute<Float>.self, from: infinite).value == -.infinity)
    }
}
