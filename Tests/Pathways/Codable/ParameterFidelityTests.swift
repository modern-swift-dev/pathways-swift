import Foundation
import Pathways
import Testing

/// Handlers and typed routes receive every parameter in the URL, unchanged.
@MainActor struct ParameterFidelityTests {
    struct CountRoute: Pathway, Equatable {
        static let pattern = "/count/#r"
        let n: Int
    }

    struct TextRoute: Pathway, Equatable {
        static let pattern = "/text/:id"
        let id: String
        let text: String
        var tags: [String] = []
    }

    @Test func `an undecodable fragment parameter has no value`() throws {
        let url = try #require(URL(string: "https://example.com/count?a=%FF#r?n=%FF&m=2"))
        #expect(PathwayRequest(url: url, supportFragmentParams: true).queryItems == [
            URLQueryItem(name: "a", value: nil),
            URLQueryItem(name: "n", value: nil),
            URLQueryItem(name: "m", value: "2")
        ])
    }

    @Test func `an undecodable fragment parameter wins and fails to decode`() {
        var router = PathwayRouter()
        router.register(host: "example.com", CountRoute.self, supportFragmentParams: true) { _, _ in
            Issue.record("The standard value replaced the fragment's")
            return .handled
        }
        #expect(throws: PathwayError.notDecodable(key: "n", value: "")) {
            try router.handle(#require(URL(string: "https://example.com/count?n=1#r?n=%FF")))
        }
    }

    @Test(arguments: ["#complete?token=a", "#", "?token=b", "?", "other?c=d", "/abs", "//other.com/a?e=f"])
    func `relative URLs deliver the parameters of their absolute form`(_ reference: String) throws {
        let base = try #require(URL(string: "https://example.com/callback?state=x"))
        let url = try #require(URL(string: reference, relativeTo: base))
        for supportFragmentParams in [false, true] {
            let relative = PathwayRequest(url: url, supportFragmentParams: supportFragmentParams)
            let absolute = PathwayRequest(url: url.absoluteURL, supportFragmentParams: supportFragmentParams)
            #expect(relative.queryItems == absolute.queryItems)
        }
    }

    @Test func `a relative fragment keeps the base URL's query`() throws {
        let base = try #require(URL(string: "https://example.com/callback?state=x"))
        let url = try #require(URL(string: "#complete?token=a", relativeTo: base))
        #expect(PathwayRequest(url: url, supportFragmentParams: true).parameters == ["state": "x", "token": "a"])
    }

    @Test(arguments: ["\u{FEFF}hello", "\u{FEFF}", "\u{FEFF}\u{FEFF}a", "\u{301}a", "a\u{FEFF}", "\u{FFFD}", "%41+ é"])
    func `strings round trip scalar for scalar`(_ text: String) throws {
        let base = try #require(URL(string: "https://example.com"))
        let url = try PathwayEncoder.shared.encode(TextRoute(id: text, text: text, tags: [text]), relativeTo: base)
        let route = try PathwayDecoder.shared.decode(TextRoute.self, from: url)
        for decoded in [route.id, route.text] + route.tags {
            #expect(Array(decoded.unicodeScalars) == Array(text.unicodeScalars))
        }
    }

    @Test func `flags repeats empty values and plus signs are unchanged`() throws {
        let query = "flag&name=1&name=2&empty=&sum=1+2&&equals=a=b"
        let expected = [
            URLQueryItem(name: "flag", value: nil),
            URLQueryItem(name: "name", value: "1"),
            URLQueryItem(name: "name", value: "2"),
            URLQueryItem(name: "empty", value: ""),
            URLQueryItem(name: "sum", value: "1+2"),
            URLQueryItem(name: "", value: nil),
            URLQueryItem(name: "equals", value: "a=b")
        ]
        let standard = try #require(URL(string: "https://example.com/a?\(query)"))
        #expect(PathwayRequest(url: standard).queryItems == expected)
        // Fragment parameters skip nameless pairs.
        let fragment = try #require(URL(string: "https://example.com/a#r?\(query)"))
        #expect(PathwayRequest(url: fragment, supportFragmentParams: true).queryItems == expected.filter { !$0.name.isEmpty })
    }
}
