import Foundation
import Pathways
import Testing

struct URLFieldTests {
    private struct RedirectRoute: Pathway, Equatable {
        static let pattern = "/open/:page"
        let page: URL
        var redirect: URL?
        var link: [URL] = []
    }

    @Test func `urls round trip in every position`() throws {
        let target = try #require(URL(string: "https://example.com/a?b=c&d=e%20f#g"))
        let custom = try #require(URL(string: "myapp:///products/42"))
        let route = RedirectRoute(page: target, redirect: target, link: [custom, target])
        let base = try #require(URL(string: "https://localhost"))

        let url = try PathwayEncoder.shared.encode(route, relativeTo: base)
        #expect(try PathwayDecoder.shared.decode(RedirectRoute.self, from: url) == route)
    }

    @Test func `unescaped query URLs decode`() throws {
        let url = try #require(URL(string: "https://localhost/open/home?redirect=https://example.com/a"))
        let route = try PathwayDecoder.shared.decode(RedirectRoute.self, from: url)
        #expect(route.page.absoluteString == "home")
        #expect(route.redirect?.absoluteString == "https://example.com/a")
    }

    @Test func `invalid URLs name the key`() throws {
        let url = try #require(URL(string: "https://localhost/open/home?redirect="))
        #expect(throws: PathwayError.notDecodable(key: "redirect", value: "")) {
            try PathwayDecoder.shared.decode(RedirectRoute.self, from: url)
        }
    }
}
