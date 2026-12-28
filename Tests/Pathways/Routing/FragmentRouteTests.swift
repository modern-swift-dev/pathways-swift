import Foundation
import Pathways
import Testing

/// A pattern that names a fragment matches exactly the URLs it describes.
@MainActor struct FragmentRouteTests {
    private struct FragmentUserRoute: Pathway {
        static let pattern = "/#/users/:id"
        let id: Int
    }

    private struct AppRoute: Pathway {
        static let pattern = "/app/#/"
    }

    private struct ItemRoute: Pathway {
        static let pattern = "/items/:id/#edit"
        let id: String
    }

    private func handles(_ address: String, path: String, matching: PathwayMatchPolicy) throws -> Bool {
        var router = PathwayRouter()
        router.register(host: "example.com", path: path, matching: matching) { _ in }
        return try router.handle(#require(URL(string: address)))
    }

    @Test(arguments: [
        ("/#/", "https://example.com/#/"),
        ("/callback/#complete", "https://example.com/callback#complete"),
        ("/callback/#complete", "https://example.com/callback#complete/"),
        ("/callback/#complete", "https://example.com/callback/#complete/?token=a")
    ])
    func `exact matching ignores one trailing slash in the fragment`(path: String, address: String) throws {
        #expect(try handles(address, path: path, matching: .exact))
    }

    @Test(arguments: ["https://example.com/callback#complete//", "https://example.com/callback#complete/more"])
    func `exact matching rejects a longer fragment`(address: String) throws {
        #expect(try handles(address, path: "/callback/#complete", matching: .exact) == false)
    }

    @Test func `exact typed fragment routes decode with a trailing slash`() throws {
        var router = PathwayRouter()
        var received: Int?
        router.register(host: "example.com", FragmentUserRoute.self, matching: .exact) { route, _ in received = route.id }

        #expect(try router.handle(#require(URL(string: "https://example.com/#/users/7/"))))
        #expect(received == 7)
    }

    @Test(arguments: ["/app/#", "/app#", "/app/#/", "/app#/", "/app/#?tab=a"], [PathwayMatchPolicy.prefix, .exact])
    func `empty fragment routes match`(path: String, matching: PathwayMatchPolicy) throws {
        let address = "https://example.com" + path
        let url = try #require(URL(string: address))
        var router = PathwayRouter()
        router.register(host: "example.com", AppRoute.self, matching: matching) { _, _ in }

        #expect(try router.handle(url))
        #expect(try handles(address, path: "/app/#/", matching: matching))
        _ = try PathwayDecoder.shared.decode(AppRoute.self, from: url)
    }

    @Test(arguments: ["/app", "/app/", "/app?tab=a"])
    func `empty fragment routes need a fragment`(path: String) throws {
        let address = "https://example.com" + path
        #expect(try handles(address, path: "/app/#/", matching: .prefix) == false)
        #expect(throws: PathwayError.invalidURL) {
            try PathwayDecoder.shared.decode(AppRoute.self, from: #require(URL(string: address)))
        }
    }

    @Test func `an escaped number sign is path text`() throws {
        #expect(try handles("https://example.com/callback/%23complete", path: "/callback/#complete", matching: .prefix) == false)
        #expect(try handles("https://example.com/callback/%23complete#complete", path: "/callback/#complete", matching: .prefix) == false)
    }

    @Test func `fragment patterns match only where the fragment starts`() throws {
        #expect(throws: PathwayError.invalidURL) {
            try PathwayDecoder.shared.decode(ItemRoute.self, from: #require(URL(string: "https://example.com/items#top/#edit")))
        }
        let route = try PathwayDecoder.shared.decode(ItemRoute.self, from: #require(URL(string: "https://example.com/items/%23top#edit")))
        #expect(route.id == "#top")
    }
}
