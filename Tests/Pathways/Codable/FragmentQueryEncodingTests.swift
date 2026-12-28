import Foundation
import Pathways
import Testing

/// A fragment route's query fields are written before its fragment, where
/// every reader of the URL looks for them.
@MainActor struct FragmentQueryEncodingTests {
    struct CallbackRoute: Pathway, Equatable {
        static let pattern = "/callback/#complete"
        let token: String
        var state: String?
        var scope: [String] = []
    }

    struct EmptyFragmentRoute: Pathway, Equatable {
        static let pattern = "/app/#/"
        let tab: String
    }

    struct PlaceholderRoute: Pathway, Equatable {
        static let pattern = "/teams/:team/#/users/:id"
        let team: String
        let id: Int
        let page: Int
    }

    struct RootFragmentRoute: Pathway, Equatable {
        static let pattern = "/#/users/:id"
        let id: Int
        var page: Int?
    }

    private func expectRoundTrip<T: Pathway & Equatable>(_ route: T, path: String) throws {
        #expect(try PathwayEncoder.shared.encode(route) == path)

        let base = try #require(URL(string: "https://example.com"))
        let relative = try PathwayEncoder.shared.encode(route, relativeTo: base)
        #expect(relative.absoluteString == "https://example.com" + path)

        for url in try [relative, #require(URL(string: "https://example.com" + path))] {
            #expect(try PathwayDecoder.shared.decode(T.self, from: url) == route)
            for supportFragmentParams in [false, true] {
                var router = PathwayRouter()
                var received: T?
                router.register(host: "example.com", T.self, matching: .exact, supportFragmentParams: supportFragmentParams) { route, _ in
                    received = route
                    return .handled
                }
                #expect(try router.handle(url))
                #expect(received == route)
            }
        }
    }

    @Test func `required optional and array fields round trip`() throws {
        try expectRoundTrip(CallbackRoute(token: "a"), path: "/callback/?token=a#complete")
        try expectRoundTrip(
            CallbackRoute(token: "a#b?c", state: "x", scope: ["read", "write"]),
            path: "/callback/?token=a%23b?c&state=x&scope=read&scope=write#complete"
        )
    }

    @Test func `empty fragment routes round trip`() throws {
        try expectRoundTrip(EmptyFragmentRoute(tab: "home"), path: "/app/?tab=home#")
    }

    @Test func `fragment routes with placeholders round trip`() throws {
        try expectRoundTrip(PlaceholderRoute(team: "a/b", id: 7, page: 2), path: "/teams/a%2Fb/?page=2#/users/7")
        try expectRoundTrip(RootFragmentRoute(id: 7, page: 2), path: "/?page=2#/users/7")
        try expectRoundTrip(RootFragmentRoute(id: 7), path: "/#/users/7")
    }

    @Test func `parameters after the fragment route still decode`() throws {
        var router = PathwayRouter()
        var received: CallbackRoute?
        router.register(host: "example.com", CallbackRoute.self, supportFragmentParams: true) { route, _ in
            received = route
            return .handled
        }
        #expect(try router.handle(#require(URL(string: "https://example.com/callback/#complete?token=a&scope=read"))))
        #expect(received == CallbackRoute(token: "a", scope: ["read"]))
    }
}
