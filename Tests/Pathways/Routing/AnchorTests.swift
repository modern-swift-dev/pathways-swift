import Foundation
import Pathways
import Testing

/// A fragment that no pattern names, such as a web page anchor, does not affect routing.
@MainActor struct AnchorTests {
    private struct ProductRoute: Pathway {
        static let pattern = "/products/:id"
        let id: String
    }

    @Test(arguments: [PathwayMatchPolicy.prefix, .exact], [false, true])
    func `anchors do not affect matching`(_ matching: PathwayMatchPolicy, _ supportFragmentParams: Bool) throws {
        var router = PathwayRouter()
        var visited: [String] = []
        router.register(host: "localhost", path: "/products", matching: matching, supportFragmentParams: supportFragmentParams) { _ in
            visited.append("list")
        }
        router.register(host: "localhost", ProductRoute.self, matching: matching, supportFragmentParams: supportFragmentParams) { route, _ in
            visited.append(route.id)
        }

        #expect(try router.handle(#require(URL(string: "https://localhost/products#top"))))
        #expect(try router.handle(#require(URL(string: "https://localhost/products/42#reviews"))))
        #expect(try router.handle(#require(URL(string: "https://localhost/products/42#/a/b"))))
        #expect(visited == ["list", "42", "42"])
    }

    @Test func `anchors do not fill placeholders`() throws {
        let url = try #require(URL(string: "https://localhost/products#top"))
        #expect(throws: PathwayError.invalidURL) {
            try PathwayDecoder.shared.decode(ProductRoute.self, from: url)
        }
    }

    @Test func `fragment routes beat their path`() throws {
        var router = PathwayRouter()
        var visited: [String] = []
        router.register(host: "localhost", path: "/callback") { _ in visited.append("path") }
        router.register(host: "localhost", path: "/callback/#complete") { _ in visited.append("fragment") }

        #expect(try router.handle(#require(URL(string: "https://localhost/callback#complete"))))
        #expect(try router.handle(#require(URL(string: "https://localhost/callback#other"))))
        #expect(visited == ["fragment", "path"])
    }
}
