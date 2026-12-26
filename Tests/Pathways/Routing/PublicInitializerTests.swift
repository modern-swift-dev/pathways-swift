import Foundation
import Pathways
import Testing

/// Imports Pathways without `@testable`, as an app or a custom router does.
struct PublicInitializerTests {
    @Test func `requests match the ones a router delivers`() throws {
        let url = try #require(URL(string: "https://localhost/search?q=a&q=b&debug#done?token=c"))

        let request = PathwayRequest(url: url)
        #expect(request.url == url)
        #expect(request.parameters == ["q": "b", "debug": ""])
        #expect(request.queryItems.map(\.name) == ["q", "q", "debug"])
        #expect(PathwayRequest(url: url, supportFragmentParams: true).parameters["token"] == "c")
    }

    @Test func `registration identifiers are distinct`() {
        #expect(PathwayRegistrationID() != PathwayRegistrationID())
    }
}
