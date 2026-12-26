import Foundation
import Pathways
import Testing

@MainActor struct FragmentFieldTests {
    private struct CallbackRoute: Pathway, Equatable {
        static let pattern = "/callback/#complete"
        let token: String
        var state: String?
    }

    private func route(_ address: String, supportFragmentParams: Bool) throws -> CallbackRoute? {
        var router = PathwayRouter()
        router.baseHost = "example.com"
        var received: CallbackRoute?
        router.register(CallbackRoute.self, supportFragmentParams: supportFragmentParams) { route, _ in
            received = route
            return .handled
        }
        _ = try router.handle(#require(URL(string: address)))
        return received
    }

    @Test func `typed routes decode fields from fragment parameters`() throws {
        let route = try route("https://example.com/callback#complete?token=abc&state=x", supportFragmentParams: true)
        #expect(route == CallbackRoute(token: "abc", state: "x"))
    }

    @Test func `fragment parameters win over standard ones`() throws {
        let route = try route("https://example.com/callback?token=query&state=kept#complete?token=fragment", supportFragmentParams: true)
        #expect(route == CallbackRoute(token: "fragment", state: "kept"))
    }

    @Test func `fragment parameters are ignored without the option`() throws {
        #expect(throws: PathwayError.notFound(key: "token")) {
            try route("https://example.com/callback#complete?token=abc", supportFragmentParams: false)
        }
    }
}
