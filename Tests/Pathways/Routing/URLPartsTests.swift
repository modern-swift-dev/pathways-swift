import Foundation
@testable import Pathways
import Testing

@MainActor struct URLPartsTests {
    private struct SearchRoute: Pathway, Equatable {
        static let pattern = "/search/:category"
        let category: String
        let page: Int
    }

    @Test func `relative URLs from the encoder route with their query`() throws {
        let base = try #require(URL(string: "https://example.com/ignored?base=1"))
        let url = try PathwayEncoder.shared.encode(SearchRoute(category: "books", page: 2), relativeTo: base)
        var router = PathwayRouter()
        router.baseHost = "example.com"
        var received: (SearchRoute, [String: String])?
        router.register(SearchRoute.self) { route, request in
            received = (route, request.parameters)
            return .handled
        }

        #expect(try router.handle(url))
        #expect(received?.0 == SearchRoute(category: "books", page: 2))
        #expect(received?.1 == ["page": "2"])
    }

    @Test func `parts split path query and fragment in one parse`() throws {
        let parts = try PathwayURLParts(url: #require(URL(string: "https://example.com/a/b%2Fc?x=1&x=2#/route/d?y=3")))
        #expect(parts.pathComponents == ["a", "b/c"])
        #expect(parts.pathAndFragmentComponents == ["a", "b/c", "#", "route", "d"])
        #expect(parts.queryItems == [URLQueryItem(name: "x", value: "1"), URLQueryItem(name: "x", value: "2")])
        #expect(parts.fragmentQueryItems == [URLQueryItem(name: "y", value: "3")])
        #expect(parts.queryItems(supportFragmentParams: true).map(\.name) == ["x", "x", "y"])
    }
}
