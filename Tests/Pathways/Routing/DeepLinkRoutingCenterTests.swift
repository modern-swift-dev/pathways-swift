import Foundation
import Pathways
import Testing

@Suite(.serialized)
@MainActor struct PathwayRoutingCenterTests {

    @Test func `path URL`() throws {
        let url = try #require(URL(string: "http://localhost/darth/vader"))

        var center = PathwayRouter()
        center.register(host: "localhost", TestMultiFieldTypesPathway.self, handler: { _, _ in
            Issue.record("invalid handler invoked")
        })

        center.register(host: "localhost", TestSingleFieldPathway.self, handler: { _, _ in
            Issue.record("invalid handler invoked")
        })

        center.register(host: "localhost", path: "/darth/vader", handler: { _ in
            // nothing do
        })

        center.register(path: "/darth", handler: { _ in
            Issue.record("invalid handler invoked")
        })

        #expect(try center.handle(url) == true)
    }

    @Test func `short URL`() throws {
        let url = try #require(URL(string: "http://localhost/user/1"))

        var center = PathwayRouter()
        center.register(host: "localhost", TestMultiFieldTypesPathway.self, handler: { _, _ in
            Issue.record("invalid handler invoked")
        })

        center.register(host: "localhost", TestSingleFieldPathway.self, handler: { _, _ in
            // nothing to do
        })

        center.register(host: "localhost", path: "/darth/vader", handler: { _ in
            Issue.record("invalid handler invoked")
        })

        #expect(try center.handle(url) == true)
    }

    @Test func `long URL`() throws {
        let url = try #require(URL(string: "http://localhost/user/1/picture/2"))

        var center = PathwayRouter()
        center.register(host: "localhost", TestMultiFieldTypesPathway.self, handler: { _, _ in
            // nothing to do
        })

        center.register(host: "localhost", TestSingleFieldPathway.self, handler: { _, _ in
            Issue.record("invalid handler invoked")
        })

        center.register(host: "localhost", path: "/darth/vader", handler: { _ in
            Issue.record("invalid handler invoked")
        })

        #expect(try center.handle(url) == true)
    }

    @Test func `dummy URL`() throws {
        let url = try #require(URL(string: "http://localhost/foo/1/bar/2"))

        var center = PathwayRouter()
        center.register(host: "localhost", TestMultiFieldTypesPathway.self, handler: { _, _ in
            Issue.record("invalid handler invoked")
        })

        center.register(host: "localhost", TestSingleFieldPathway.self, handler: { _, _ in
            Issue.record("invalid handler invoked")
        })

        center.register(host: "localhost", path: "/darth/vader", handler: { _ in
            Issue.record("invalid handler invoked")
        })

        #expect(try center.handle(url) == false)
    }

    @Test func reset() throws {
        let url1 = try #require(URL(string: "http://localhost/user/1/picture/2"))

        var center = PathwayRouter()
        center.register(host: "localhost", TestMultiFieldTypesPathway.self, handler: { _, _ in
            // nothing to do
        })

        #expect(try center.handle(url1) == true)
        center.reset()
        #expect(try center.handle(url1) == false)
    }

    @Test func `prefix matching remains the default`() throws {
        let url = try #require(URL(string: "https://localhost/user/1/details"))
        var invoked = false

        var center = PathwayRouter()
        center.register(host: "localhost", TestSingleFieldPathway.self) { _, _ in
            invoked = true
        }

        #expect(try center.handle(url))
        #expect(invoked)
    }

    @Test func `exact path registration rejects similar and trailing paths`() throws {
        let matchedURL = try #require(URL(string: "https://localhost/settings?tab=account"))
        let normalizedURL = try #require(URL(string: "https://localhost//settings"))
        let similarURL = try #require(URL(string: "https://localhost/settings-and-privacy"))
        let trailingURL = try #require(URL(string: "https://localhost/settings/privacy"))
        let otherHostURL = try #require(URL(string: "https://other.example/settings"))
        var receivedParameters: [String: String] = [:]

        var center = PathwayRouter()
        center.register(host: "localhost", path: "/settings", matching: .exact) { parameters in
            receivedParameters = parameters
        }

        #expect(try center.handle(matchedURL))
        #expect(receivedParameters == ["tab": "account"])
        #expect(try center.handle(normalizedURL))
        #expect(try center.handle(similarURL) == false)
        #expect(try center.handle(trailingURL) == false)
        #expect(try center.handle(otherHostURL) == false)
    }

    @Test func `prefix typed placeholders do not span components`() throws {
        var center = PathwayRouter()
        center.register(host: "localhost", TestMultiFieldPathway.self) { _, _ in
            Issue.record("placeholder matched more than one component")
        }

        #expect(try center.handle(#require(URL(string: "https://localhost/user/1/2/type/admin"))) == false)
    }

    @Test func `prefix path registration matches whole components only`() throws {
        var center = PathwayRouter()
        center.register(host: "localhost", path: "/settings") { _ in }

        #expect(try center.handle(#require(URL(string: "https://localhost/settings"))))
        #expect(try center.handle(#require(URL(string: "https://localhost/settings/privacy"))))
        #expect(try center.handle(#require(URL(string: "https://localhost/settings-legacy"))) == false)
    }

    @Test(arguments: ["/settings", "/settings/", "settings", "//settings//"])
    func `path registrations are normalized`(_ path: String) throws {
        var center = PathwayRouter()
        center.register(host: "localhost", path: path, matching: .exact) { _ in }

        #expect(try center.handle(#require(URL(string: "https://localhost/settings"))))
        #expect(try center.handle(#require(URL(string: "https://localhost/settings/"))))
        #expect(center.registeredPatterns() == [path])
    }

    @Test func `exact typed registration matches one path component`() throws {
        let matchedURL = try #require(URL(string: "https://localhost/user/1?campaign=summer"))
        let trailingURL = try #require(URL(string: "https://localhost/user/1/details"))
        var receivedRoute: TestSingleFieldPathway?
        var receivedParameters: [String: String] = [:]

        var center = PathwayRouter()
        center.register(host: "localhost", TestSingleFieldPathway.self, matching: .exact) { route, parameters in
            receivedRoute = route
            receivedParameters = parameters
        }

        #expect(try center.handle(matchedURL))
        #expect(receivedRoute?.id == 1)
        #expect(receivedParameters == ["campaign": "summer"])
        #expect(try center.handle(trailingURL) == false)
    }

    @Test func `exact typed registration reports malformed values`() throws {
        let url = try #require(URL(string: "https://localhost/user/not-a-number"))

        var center = PathwayRouter()
        center.register(host: "localhost", TestSingleFieldPathway.self, matching: .exact) { _, _ in
            Issue.record("invalid handler invoked")
        }

        #expect(throws: (any Error).self) {
            try center.handle(url)
        }
    }

    @Test func `exact path registration preserves fragment parameters`() throws {
        let url = try #require(URL(string: "https://localhost/callback#complete?token=abc"))
        var receivedParameters: [String: String] = [:]

        var center = PathwayRouter()
        center.register(
            host: "localhost",
            path: "/callback/#complete",
            matching: .exact,
            supportFragmentParams: true
        ) { parameters in
            receivedParameters = parameters
        }

        #expect(try center.handle(url))
        #expect(receivedParameters == ["token": "abc"])
    }
}
