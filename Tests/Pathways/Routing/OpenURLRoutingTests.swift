#if canImport(SwiftUI)
    import Foundation
    @testable import Pathways
    import SwiftUI
    import Testing

    @MainActor struct OpenURLRoutingTests {
        @Test func `opened URLs use the async handling path`() async throws {
            var router = PathwayRouter()
            router.baseHost = "localhost"
            var loaded: Int?
            router.register(TestSingleFieldPathway.self) { route, _ in
                await Task.yield()
                loaded = route.id
                return .handled
            }

            try await routeOpenedURL(#require(URL(string: "https://localhost/user/5")), with: router) { error in
                Issue.record("Unexpected error: \(error)")
            }

            #expect(loaded == 5)
        }

        @Test func `routing errors reach the error hook`() async throws {
            var router: any PathwaysProviding = PathwayRouter()
            router.baseHost = "localhost"
            router.register(TestSingleFieldPathway.self) { _, _ in Issue.record("handler invoked for an undecodable route") }
            var errors: [PathwayError] = []

            try await routeOpenedURL(#require(URL(string: "https://localhost/user/abc")), with: router) { error in
                errors.append(error as? PathwayError ?? .unsupported)
            }

            #expect(errors == [.notDecodable(key: "id", value: "abc")])
        }

        @Test(.timeLimit(.minutes(1))) func `modifier action routes each URL in a task`() async throws {
            let url = try #require(URL(string: "https://localhost/user/7"))
            let id = await withCheckedContinuation { continuation in
                var router = PathwayRouter()
                router.baseHost = "localhost"
                router.register(TestSingleFieldPathway.self) { route, _ in continuation.resume(returning: route.id) }
                let action = openURLAction(routingTo: router) { error in Issue.record("Unexpected error: \(error)") }
                action(url)
            }
            #expect(id == 7)
        }

        /// SwiftUI delivers URLs through a private bridge that only a running
        /// app's scene provides, so a test cannot open one. The tests above
        /// cover the action that the modifier installs.
        @Test func `modifier wraps the view`() {
            var router = PathwayRouter()
            router.register(path: "/settings") { _ in }

            let view: Any = Text("Content").onOpenURL(routingTo: router) { _ in }
            #expect(!(view is Text))
        }
    }
#endif
