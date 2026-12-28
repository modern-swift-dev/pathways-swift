import Foundation
import Pathways
import Testing

/// `Int128` and `UInt128` work wherever the standard library offers them.
struct WideIntegerTests {
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    struct WideRoute: Pathway, Equatable {
        static let pattern = "/wide/:signed/:unsigned"
        let signed: Int128
        let unsigned: UInt128
        var offset: Int128?
        var total: UInt128?
        var offsets: [Int128] = []
        var totals: [UInt128] = []
    }

    /// Synthesized code does not reach all of the containers' 128-bit methods,
    /// so this model calls the array container's directly.
    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    struct ManualWideRoute: Pathway, Equatable {
        static let pattern = "/wide"
        let values: Values

        struct Values: Codable, Equatable {
            let signed: Int128
            let unsigned: UInt128

            init(signed: Int128, unsigned: UInt128) {
                self.signed = signed
                self.unsigned = unsigned
            }

            init(from decoder: any Decoder) throws {
                var container = try decoder.unkeyedContainer()
                signed = try container.decode(Int128.self)
                unsigned = try container.decode(UInt128.self)
            }

            func encode(to encoder: any Encoder) throws {
                var container = encoder.unkeyedContainer()
                try container.encode(signed)
                try container.encode(unsigned)
            }
        }
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    struct PlaceholderArrayRoute: PathwayEncodable {
        static let pattern = "/wide/:values"
        let values = ManualWideRoute.Values(signed: 1, unsigned: 1)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    @Test func `an array in a placeholder is unsupported`() {
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(PlaceholderArrayRoute())
        }
    }

    private func url(_ path: String) throws -> URL {
        try #require(URL(string: "https://example.com" + path))
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    @Test func `the smallest and largest values round trip`() throws {
        let route = WideRoute(signed: .min, unsigned: .max, offset: .max, total: .min, offsets: [.min, 0, .max], totals: [.max, .min])
        let path = try PathwayEncoder.shared.encode(route)
        let min = "-170141183460469231731687303715884105728"
        let max = "170141183460469231731687303715884105727"
        let unsignedMax = "340282366920938463463374607431768211455"
        #expect(path == "/wide/\(min)/\(unsignedMax)?offset=\(max)&total=0&offsets=\(min)&offsets=0&offsets=\(max)&totals=\(unsignedMax)&totals=0")
        #expect(try PathwayDecoder.shared.decode(WideRoute.self, from: url(path)) == route)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    @Test func `hand written array containers round trip`() throws {
        let route = ManualWideRoute(values: .init(signed: -1, unsigned: .max))
        let path = try PathwayEncoder.shared.encode(route)
        #expect(path == "/wide?values=-1&values=340282366920938463463374607431768211455")
        #expect(try PathwayDecoder.shared.decode(ManualWideRoute.self, from: url(path)) == route)
    }

    @available(macOS 15, iOS 18, tvOS 18, watchOS 11, visionOS 2, *)
    @Test(arguments: [
        ("/wide/170141183460469231731687303715884105728/1", "signed", "170141183460469231731687303715884105728"),
        ("/wide/1/-1", "unsigned", "-1"),
        ("/wide/1/1?offset=x", "offset", "x"),
        ("/wide/1/1?total=340282366920938463463374607431768211456", "total", "340282366920938463463374607431768211456"),
        ("/wide/1/1?offsets=1&offsets=1.5", "offsets", "1.5"),
        ("/wide/1/1?totals=", "totals", "")
    ])
    func `out of range and malformed values name the key and value`(path: String, key: String, value: String) {
        #expect(throws: PathwayError.notDecodable(key: key, value: value)) {
            try PathwayDecoder.shared.decode(WideRoute.self, from: url(path))
        }
    }
}
