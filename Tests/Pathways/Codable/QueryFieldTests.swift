import Foundation
import Pathways
import Testing

struct QueryFieldTests {
    enum SortOrder: String, Codable, Equatable {
        case ascending = "asc"
        case descending = "desc"
    }

    struct SearchRoute: Pathway, Equatable {
        static let pattern = "/search/:category"

        let category: String
        var campaign: String?
        var page: Int
        var sort: SortOrder?

        enum CodingKeys: String, CodingKey {
            case category
            case campaign
            case page
            case sort = "order"
        }
    }

    private struct TypedQueryRoute: Pathway, Equatable {
        static let pattern = "/events"

        let id: UUID
        let since: Date
        let ratio: Double
        let isPublic: Bool
    }

    @Test func `non placeholder fields decode from query parameters`() throws {
        let url = try #require(URL(string: "https://localhost/search/books?page=2&campaign=summer&order=desc"))
        let route = try PathwayDecoder.shared.decode(SearchRoute.self, from: url)
        #expect(route == SearchRoute(category: "books", campaign: "summer", page: 2, sort: .descending))
    }

    @Test func `absent optional query fields decode as nil`() throws {
        let url = try #require(URL(string: "https://localhost/search/books?page=1"))
        let route = try PathwayDecoder.shared.decode(SearchRoute.self, from: url)
        #expect(route == SearchRoute(category: "books", campaign: nil, page: 1, sort: nil))
    }

    @Test func `absent required query field names the key`() throws {
        let url = try #require(URL(string: "https://localhost/search/books?campaign=summer"))
        #expect(throws: PathwayError.notFound(key: "page")) {
            try PathwayDecoder.shared.decode(SearchRoute.self, from: url)
        }
    }

    @Test func `malformed query value names the key and value`() throws {
        let url = try #require(URL(string: "https://localhost/search/books?page=two"))
        #expect(throws: PathwayError.notDecodable(key: "page", value: "two")) {
            try PathwayDecoder.shared.decode(SearchRoute.self, from: url)
        }
    }

    @Test func `coding keys name the query parameter`() throws {
        let url = try #require(URL(string: "https://localhost/search/books?page=1&sort=asc"))
        #expect(try PathwayDecoder.shared.decode(SearchRoute.self, from: url).sort == nil)
    }

    @Test func `encoding writes query fields and omits absent optionals`() throws {
        let route = SearchRoute(category: "books", campaign: nil, page: 2, sort: .ascending)
        #expect(try PathwayEncoder.shared.encode(route) == "/search/books?page=2&order=asc")
        #expect(try PathwayEncoder.shared.encode(SearchRoute(category: "books", page: 1)) == "/search/books?page=1")
    }

    @Test(arguments: ["summer", "", "a&b=c", "a+b c", "é#?/%"])
    func `encoded URLs round trip`(_ campaign: String) throws {
        let route = SearchRoute(category: "a/b", campaign: campaign, page: 3, sort: .descending)
        let base = try #require(URL(string: "https://localhost"))
        let url = try PathwayEncoder.shared.encode(route, relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(SearchRoute.self, from: url) == route)
    }

    /// Many servers read a literal `+` in a query as a space.
    @Test func `plus signs and separators in a query are escaped`() throws {
        let route = SearchRoute(category: "a+b", campaign: "1+2&3=4#5", page: 1)
        #expect(try PathwayEncoder.shared.encode(route) == "/search/a+b?campaign=1%2B2%263%3D4%235&page=1")
    }

    @Test func `the decoder leaves out fragment parameters`() throws {
        let url = try #require(URL(string: "https://localhost/search/books?page=1#r?page=2&campaign=summer"))
        #expect(try PathwayDecoder.shared.decode(SearchRoute.self, from: url) == SearchRoute(category: "books", page: 1))
    }

    @Test func `scalar query fields round trip`() throws {
        let route = try TypedQueryRoute(
            id: #require(UUID(uuidString: "E621E1F8-C36C-495A-93FC-0C247A3E6E5F")),
            since: Date(timeIntervalSince1970: 1_700_000_000.5),
            ratio: 0.25,
            isPublic: true
        )
        let path = try PathwayEncoder.shared.encode(route)
        #expect(path == "/events?id=E621E1F8-C36C-495A-93FC-0C247A3E6E5F&since=2023-11-14T22:13:20.500Z&ratio=0.25&isPublic=true")
        let url = try #require(URL(string: "https://localhost" + path))
        #expect(try PathwayDecoder.shared.decode(TypedQueryRoute.self, from: url) == route)
    }

    private struct FlagRoute: Pathway, Equatable {
        static let pattern = "/flags/:pinned"
        let pinned: Bool
        var debug: Bool?
    }

    @Test(arguments: [
        ("/flags/1?debug", FlagRoute(pinned: true, debug: true)),
        ("/flags/TRUE?debug=", FlagRoute(pinned: true, debug: true)),
        ("/flags/0?debug=False", FlagRoute(pinned: false, debug: false)),
        ("/flags/false?debug=0", FlagRoute(pinned: false, debug: false)),
        ("/flags/true", FlagRoute(pinned: true, debug: nil))
    ])
    private func `bool fields accept flags and numbers`(path: String, expected: FlagRoute) throws {
        let url = try #require(URL(string: "https://localhost" + path))
        #expect(try PathwayDecoder.shared.decode(FlagRoute.self, from: url) == expected)
    }

    @Test(arguments: ["yes", "2", "on"]) func `other bool spellings name the key`(_ value: String) throws {
        let url = try #require(URL(string: "https://localhost/flags/1?debug=\(value)"))
        #expect(throws: PathwayError.notDecodable(key: "debug", value: value)) {
            try PathwayDecoder.shared.decode(FlagRoute.self, from: url)
        }
    }

    @Test func `bool fields still encode as true or false`() throws {
        #expect(try PathwayEncoder.shared.encode(FlagRoute(pinned: false, debug: true)) == "/flags/false?debug=true")
    }

    @Test @MainActor func `routed typed handlers receive query fields`() throws {
        var router = PathwayRouter()
        var received: SearchRoute?
        router.register(host: "localhost", SearchRoute.self) { route, _ in received = route }

        #expect(try router.handle(#require(URL(string: "https://localhost/search/books?page=4&order=asc"))))
        #expect(received == SearchRoute(category: "books", campaign: nil, page: 4, sort: .ascending))
    }
}
