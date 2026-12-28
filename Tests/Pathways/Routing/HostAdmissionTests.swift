import Foundation
import Pathways
import Testing

@MainActor struct HostAdmissionTests {
    @Test func `hostless registration accepts declared hosts and current base host`() throws {
        var router = PathwayRouter()
        router.register(host: "declared.example", path: "/other") { _ in }
        router.register(host: "declared.example", path: "/duplicate") { _ in }
        router.register(path: "/target") { _ in }
        let declared = try #require(URL(string: "https://declared.example/target"))
        let base = try #require(URL(string: "https://base.example/target"))
        #expect(try router.handle(declared))
        #expect(try router.handle(base) == false)
        router.baseHost = "base.example"
        #expect(try router.handle(base))
        #expect(router.registeredHosts() == ["declared.example", "declared.example"])

        var copy = router
        router.reset()
        router.register(path: "/target") { _ in }
        #expect(try router.handle(declared) == false)
        #expect(try router.handle(base))
        #expect(try copy.handle(declared))
        copy.baseHost = "new.example"
        #expect(try copy.handle(base) == false)
        #expect(try router.handle(base))
    }
}

@MainActor struct HostCaseTests {
    @Test(arguments: ["https://example.com/a", "https://EXAMPLE.com/a", "https://Example.Com/a"])
    func `registered hosts match case insensitively`(_ address: String) throws {
        var router = PathwayRouter()
        router.register(host: "Example.COM", path: "/a") { _ in }
        #expect(try router.handle(#require(URL(string: address))))
        #expect(router.registeredHosts() == ["example.com"])
    }

    @Test(arguments: ["https://example.com/user/1", "https://EXAMPLE.com/user/1"])
    func `typed registrations match hosts case insensitively`(_ address: String) throws {
        var router = PathwayRouter()
        router.register(host: "Example.COM", TestSingleFieldPathway.self) { _, _ in }
        #expect(try router.handle(#require(URL(string: address))))
        #expect(router.registeredHosts() == ["example.com"])
    }

    @Test func `registered hosts and patterns are sorted`() {
        var router = PathwayRouter()
        router.register(host: "b.example", path: "/c") { _ in }
        router.register(host: "C.example", path: "/a") { _ in }
        router.register(host: "a.example", TestSingleFieldPathway.self) { _, _ in }
        router.register(path: "/b") { _ in }
        #expect(router.registeredHosts() == ["a.example", "b.example", "c.example"])
        #expect(router.registeredPatterns() == ["/a", "/b", "/c", "/user/:id"])
    }

    @Test func `base host matches case insensitively`() throws {
        var router = PathwayRouter()
        router.baseHost = "Base.Example"
        router.register(path: "/target") { _ in }
        #expect(try router.handle(#require(URL(string: "https://base.EXAMPLE/target"))))
    }
}

@MainActor struct SchemeAdmissionTests {
    @Test func `any scheme is accepted by default`() throws {
        var router = PathwayRouter()
        router.register(host: "example.com", path: "/a") { _ in }
        #expect(router.allowedSchemes == nil)
        #expect(try router.handle(#require(URL(string: "ftp://example.com/a"))))
    }

    @Test(arguments: [
        ("https://example.com/a", true),
        ("HTTPS://example.com/a", true),
        ("http://example.com/a", false),
        ("ftp://example.com/a", false)
    ])
    func `allowed schemes restrict routing`(address: String, expected: Bool) throws {
        var router = PathwayRouter()
        router.allowedSchemes = ["HTTPS"]
        router.register(host: "example.com", path: "/a") { _ in }
        #expect(try router.handle(#require(URL(string: address))) == expected)
    }

    @Test(arguments: ["//example.com/a", "//example.com/products/42", "/a", "a"])
    func `urls without a scheme are rejected`(address: String) throws {
        var router = PathwayRouter()
        router.register(host: "example.com", path: "/a") { _ in Issue.record("path handler admitted a URL without a scheme") }
        router.register(path: "/a") { _ in Issue.record("hostless handler admitted a URL without a scheme") }
        router.register(host: "example.com", TestSingleFieldPathway.self) { _, _ in Issue.record("typed handler admitted a URL without a scheme") }
        router.fallback = { _ in Issue.record("fallback ran for a URL without a scheme") }

        #expect(try router.handle(#require(URL(string: address))) == false)
    }

    @Test func `clearing allowed schemes accepts any scheme again`() throws {
        var router = PathwayRouter()
        router.register(host: "example.com", path: "/a") { _ in }
        router.allowedSchemes = ["https"]
        #expect(try router.handle(#require(URL(string: "ftp://example.com/a"))) == false)

        router.allowedSchemes = nil
        #expect(try router.handle(#require(URL(string: "ftp://example.com/a"))))
    }

    @Test func `reset keeps the scheme restriction and base host`() throws {
        var router = PathwayRouter()
        router.baseHost = "example.com"
        router.allowedSchemes = ["https"]
        router.reset()
        router.register(path: "/a") { _ in }

        #expect(router.allowedSchemes == ["https"])
        #expect(try router.handle(#require(URL(string: "https://example.com/a"))))
        #expect(try router.handle(#require(URL(string: "http://example.com/a"))) == false)
    }

    @Test func `allowed schemes apply through protocol`() throws {
        var router: any PathwaysProviding = PathwayRouter()
        router.allowedSchemes = ["myapp"]
        router.register(host: "products", path: "/", matching: .prefix, supportFragmentParams: false) { _ in }
        #expect(try router.handle(#require(URL(string: "myapp://products/42"))))
        #expect(try router.handle(#require(URL(string: "https://products/42"))) == false)
    }
}

@MainActor struct HostlessURLTests {
    private struct ProductRoute: Pathway {
        static let pattern = "/products/:productID"
        let productID: Int
    }

    @Test(arguments: [PathwayMatchPolicy.prefix, .exact])
    func `hostless URL reaches hostless typed registration`(_ policy: PathwayMatchPolicy) throws {
        var router = PathwayRouter()
        var received: Int?
        router.register(ProductRoute.self, matching: policy) { route, _ in received = route.productID }

        #expect(try router.handle(#require(URL(string: "myapp:///products/42"))))
        #expect(received == 42)
    }

    @Test func `hostless URL reaches hostless path registration`() throws {
        var router: any PathwaysProviding = PathwayRouter()
        var received: [String: String]?
        router.register(path: "/settings") { received = $0 }

        #expect(try router.handle(#require(URL(string: "myapp:///settings/privacy?tab=a"))))
        #expect(received == ["tab": "a"])
    }

    @Test func `hostless URL is rejected when the base host is set`() throws {
        var router = PathwayRouter()
        router.baseHost = "example.com"
        router.register(path: "/settings") { _ in Issue.record("hostless URL admitted for a base host") }

        #expect(try router.handle(#require(URL(string: "myapp:///settings"))) == false)
    }

    /// The host's escapes are not valid UTF-8, so `URL.host` reports none.
    @Test(arguments: ["https://%FF.evil.com/settings", "myapp://%FF/settings", "https://user@%C3%28.example:80/settings"])
    func `a URL with an undecodable host is not hostless`(_ address: String) async throws {
        var router = PathwayRouter()
        router.register(host: "example.com", path: "/settings") { _ in Issue.record("undecodable host matched a host") }
        router.register(path: "/settings") { _ in Issue.record("undecodable host reached a hostless registration") }
        router.fallback = { _ in Issue.record("undecodable host reached the fallback") }
        let url = try #require(URL(string: address))

        #expect(try await router.handle(url) == false)
        let handleSynchronously: @MainActor (URL) throws -> Bool = { try router.handle($0) }
        #expect(try handleSynchronously(url) == false)
    }

    @Test func `host specific registrations never match a hostless URL`() throws {
        var router = PathwayRouter()
        router.register(host: "", path: "/settings") { _ in Issue.record("empty host matched a hostless URL") }
        router.register(host: "products", path: "/settings") { _ in Issue.record("host matched a hostless URL") }
        router.register(host: "products", ProductRoute.self) { _, _ in Issue.record("host matched a hostless URL") }

        #expect(try router.handle(#require(URL(string: "myapp:///settings"))) == false)
        #expect(try router.handle(#require(URL(string: "myapp:///products/42"))) == false)
    }

    @Test func `hostless URL skips host specific registrations for the same path`() throws {
        var router = PathwayRouter()
        var selected: [String] = []
        router.register(host: "products", path: "/settings") { _ in selected.append("host") }
        router.register(path: "/settings") { _ in selected.append("hostless") }

        #expect(try router.handle(#require(URL(string: "myapp:///settings"))))
        #expect(try router.handle(#require(URL(string: "myapp://products/settings"))))
        #expect(selected == ["hostless", "host"])
    }

    @Test(arguments: [("myapp:///settings", true), ("MYAPP:///settings", true), ("other:///settings", false)])
    func `scheme allowlist applies to hostless URLs`(address: String, expected: Bool) throws {
        var router = PathwayRouter()
        router.allowedSchemes = ["myapp"]
        router.register(path: "/settings") { _ in }

        #expect(try router.handle(#require(URL(string: address))) == expected)
    }

    @Test func `relative URL without scheme is not routed`() throws {
        var router = PathwayRouter()
        router.register(path: "/settings") { _ in Issue.record("relative URL routed") }

        #expect(try router.handle(#require(URL(string: "/settings"))) == false)
    }
}
