import Foundation
import Pathways
import Testing

struct ArrayFieldTests {
    enum Tab: String, Codable { case home, search }

    struct FilterRoute: Pathway, Equatable {
        static let pattern = "/filter/:category"
        let category: String
        var tag: [String] = []
        var page: [Int]?
        var tab: [Tab]?
        var id: [UUID]?
        var at: [Date]?
        var flag: [Bool]?
    }

    @Test func `repeated query items decode in URL order`() throws {
        let url = try #require(URL(string: "https://localhost/filter/books?tag=b&page=1&tag=a&tab=search&tab=home&flag&flag=0&tag="))
        let route = try PathwayDecoder.shared.decode(FilterRoute.self, from: url)
        #expect(route == FilterRoute(category: "books", tag: ["b", "a", ""], page: [1], tab: [.search, .home], flag: [true, false]))
    }

    @Test func `absent arrays are empty or nil`() throws {
        let url = try #require(URL(string: "https://localhost/filter/books"))
        #expect(try PathwayDecoder.shared.decode(FilterRoute.self, from: url) == FilterRoute(category: "books"))
    }

    @Test func `arrays round trip as repeated query items`() throws {
        let route = try FilterRoute(
            category: "books",
            tag: ["a b", "&"],
            page: [],
            tab: [.home],
            id: [#require(UUID(uuidString: "E621E1F8-C36C-495A-93FC-0C247A3E6E5F"))],
            at: [Date(timeIntervalSince1970: 1_700_000_000), Date(timeIntervalSince1970: 1_700_000_000.5)],
            flag: [true, false]
        )
        let path = try PathwayEncoder.shared.encode(route)
        #expect(path == "/filter/books?tag=a%20b&tag=%26&tab=home&id=E621E1F8-C36C-495A-93FC-0C247A3E6E5F"
            + "&at=2023-11-14T22:13:20Z&at=2023-11-14T22:13:20.500Z&flag=true&flag=false")

        let url = try #require(URL(string: "https://localhost\(path)"))
        var expected = route
        expected.page = nil // An empty array writes no query items.
        #expect(try PathwayDecoder.shared.decode(FilterRoute.self, from: url) == expected)
    }

    @Test(arguments: [("page=1&page=two", "page", "two"), ("tab=home&tab=away", "tab", "away"), ("at=never", "at", "never")])
    func `malformed elements name the key and value`(query: String, key: String, value: String) throws {
        let url = try #require(URL(string: "https://localhost/filter/books?\(query)"))
        #expect(throws: PathwayError.notDecodable(key: key, value: value)) {
            try PathwayDecoder.shared.decode(FilterRoute.self, from: url)
        }
    }

    struct PlaceholderArrayRoute: PathwayDecodable {
        static let pattern = "/values/:values"
        let values: [Int]
    }

    struct NestedArrayRoute: Pathway {
        static let pattern = "/nested"
        let values: [[Int]]
    }

    @Test func `placeholder and nested arrays are unsupported`() throws {
        #expect(throws: PathwayError.unsupported) {
            try PathwayDecoder.shared.decode(PlaceholderArrayRoute.self, from: #require(URL(string: "https://localhost/values/1")))
        }
        #expect(throws: PathwayError.unsupported) {
            try PathwayDecoder.shared.decode(NestedArrayRoute.self, from: #require(URL(string: "https://localhost/nested?values=1")))
        }
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(NestedArrayRoute(values: [[1]]))
        }
    }

    /// Uses an array container the way Array's own Codable conformance does not.
    struct ManualArrayRoute: Pathway {
        static let pattern = "/manual"

        enum Kind: String, CaseIterable, Codable { case nilElement, nested, nestedArray, superclass, pastEnd }
        enum CodingKeys: String, CodingKey { case kind, values }

        let kind: Kind

        init(kind: Kind) {
            self.kind = kind
        }

        /// Decoding reads the kind from the first `values` item.
        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            kind = try container.decode(DecodedValues.self, forKey: .values).kind
        }

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(kind, forKey: .kind)
            try container.encode(Values(kind: kind), forKey: .values)
        }

        struct DecodedValues: Decodable {
            let kind: Kind

            init(from decoder: any Decoder) throws {
                var array = try decoder.unkeyedContainer()
                #expect(array.count == 1)
                #expect(array.codingPath.map(\.stringValue) == ["values"])
                kind = try array.decode(Kind.self)
                #expect(array.currentIndex == 1)
                switch kind {
                    case .nilElement:
                        #expect(try array.decodeNil() == false)
                    case .nested:
                        _ = try array.nestedContainer(keyedBy: CodingKeys.self)
                    case .nestedArray:
                        _ = try array.nestedUnkeyedContainer()
                    case .superclass:
                        _ = try array.superDecoder()
                    case .pastEnd:
                        _ = try array.decode(String.self)
                }
            }
        }

        struct Values: Encodable {
            let kind: Kind

            func encode(to encoder: any Encoder) throws {
                var array = encoder.unkeyedContainer()
                switch kind {
                    case .nilElement:
                        try array.encodeNil()
                    case .nested:
                        var nested = array.nestedContainer(keyedBy: CodingKeys.self)
                        try nested.encode(1, forKey: .values)
                    case .nestedArray:
                        var nested = array.nestedUnkeyedContainer()
                        try nested.encode(1)
                    case .superclass:
                        var nested = array.superEncoder().singleValueContainer()
                        try nested.encode(1)
                    case .pastEnd:
                        try array.encode("only")
                        #expect(array.count == 1)
                        #expect(array.codingPath.map(\.stringValue) == ["values"])
                }
            }
        }
    }

    @Test(arguments: [ManualArrayRoute.Kind.nested, .nestedArray, .superclass])
    func `nested containers inside arrays are unsupported`(_ kind: ManualArrayRoute.Kind) throws {
        #expect(throws: PathwayError.unsupported) {
            try PathwayEncoder.shared.encode(ManualArrayRoute(kind: kind))
        }
        #expect(throws: PathwayError.unsupported) {
            try PathwayDecoder.shared.decode(ManualArrayRoute.self, from: #require(URL(string: "https://localhost/manual?values=\(kind.rawValue)")))
        }
    }

    @Test func `array elements are never nil and cannot encode nil`() throws {
        #expect(throws: PathwayError.notEncodable(key: "values", value: nil)) {
            try PathwayEncoder.shared.encode(ManualArrayRoute(kind: .nilElement))
        }
        let url = try #require(URL(string: "https://localhost/manual?values=nilElement"))
        #expect(try PathwayDecoder.shared.decode(ManualArrayRoute.self, from: url).kind == .nilElement)
    }

    @Test func `reading past the last element names the key`() throws {
        #expect(try PathwayEncoder.shared.encode(ManualArrayRoute(kind: .pastEnd)) == "/manual?kind=pastEnd&values=only")
        #expect(throws: PathwayError.notFound(key: "values")) {
            try PathwayDecoder.shared.decode(ManualArrayRoute.self, from: #require(URL(string: "https://localhost/manual?values=pastEnd")))
        }
    }

    @MainActor @Test func `routed arrays include fragment parameters`() throws {
        struct CallbackRoute: Pathway {
            static let pattern = "/callback/#done"
            let scope: [String]
        }
        var router = PathwayRouter()
        router.baseHost = "localhost"
        var scopes: [String]?
        router.register(CallbackRoute.self, supportFragmentParams: true) { route, _ in
            scopes = route.scope
            return .handled
        }

        #expect(try router.handle(#require(URL(string: "https://localhost/callback?scope=a#done?scope=b&scope=c"))))
        #expect(scopes == ["a", "b", "c"])
    }
}
