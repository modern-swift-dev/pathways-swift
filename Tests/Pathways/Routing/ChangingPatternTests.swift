import Foundation
import Pathways
import Testing

/// A computed pattern may change while a URL is routed, but the URL decodes
/// with the pattern that matched it. The tests share the pattern, so they run
/// one at a time.
@MainActor @Suite(.serialized) struct ChangingPatternTests {
    private struct SectionRoute: Pathway, Equatable {
        nonisolated(unsafe) static var pattern = "/:section/:id"
        let section: String
        let id: String
    }

    private var router = PathwayRouter()
    private let received = Received()

    private final class Received {
        var routes: [SectionRoute] = []
    }

    init() {
        SectionRoute.pattern = "/:section/:id"
        router.baseHost = "example.com"
        router.register(SectionRoute.self) { [received] route, _ in
            received.routes.append(route)
            return .handled
        }
    }

    private func url(_ path: String) throws -> URL {
        try #require(URL(string: "https://example.com" + path))
    }

    private let expected = [SectionRoute(section: "books", id: "42"), SectionRoute(section: "films", id: "7")]

    @Test func `synchronous routing decodes with the matched pattern`() throws {
        var router = router
        router.register(path: "/books/42") { _ in
            SectionRoute.pattern = "/:id/:section"
            return .declined
        }

        #expect(try router.handle(url("/books/42")))
        #expect(try router.handle(url("/7/films")))
        #expect(received.routes == expected)
    }

    @Test func `asynchronous routing decodes with the matched pattern`() async throws {
        var router = router
        router.register(path: "/books/42") { _ in
            await Task.yield()
            SectionRoute.pattern = "/:id/:section"
            return .declined
        }

        #expect(try await router.handle(url("/books/42")))
        #expect(try await router.handle(url("/7/films")))
        #expect(received.routes == expected)
    }
}
