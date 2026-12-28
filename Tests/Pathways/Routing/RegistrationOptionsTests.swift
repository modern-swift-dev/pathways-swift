import Foundation
import Pathways
import Testing

/// Every `register` form must honour the options it accepts.
@MainActor struct RegistrationOptionsTests {
    struct ItemRoute: Pathway {
        static let pattern = "/items/:id"
        let id: Int
        var token: String?
    }

    /// The twelve convenience forms, named for their host, route, and handler.
    enum Form: CaseIterable {
        case hostTypedDictionary
        case hostTypedRequest
        case hostTypedAsync
        case typedDictionary
        case typedRequest
        case typedAsync
        case hostPathDictionary
        case hostPathRequest
        case hostPathAsync
        case pathDictionary
        case pathRequest
        case pathAsync

        var isTyped: Bool {
            switch self {
                case .hostTypedDictionary,
                     .hostTypedRequest,
                     .hostTypedAsync,
                     .typedDictionary,
                     .typedRequest,
                     .typedAsync:
                    true
                case .hostPathDictionary,
                     .hostPathRequest,
                     .hostPathAsync,
                     .pathDictionary,
                     .pathRequest,
                     .pathAsync:
                    false
            }
        }
    }

    /// What a handler received. Path handlers receive no route.
    struct Received: Equatable {
        var parameters: [String: String]
        var token: String?
    }

    private func routed(
        _ form: Form,
        _ address: String,
        matching: PathwayMatchPolicy = .prefix,
        supportFragmentParams fragment: Bool = false
    ) async throws -> Received? {
        var router = PathwayRouter()
        router.baseHost = "example.com"
        let host = "example.com"
        let path = "/items/7"
        var received: Received?
        switch form {
            case .hostTypedDictionary:
                router.register(host: host, ItemRoute.self, matching: matching, supportFragmentParams: fragment) { route, parameters in
                    received = Received(parameters: parameters, token: route.token)
                }
            case .hostTypedRequest:
                router.register(host: host, ItemRoute.self, matching: matching, supportFragmentParams: fragment) { route, request in
                    received = Received(parameters: request.parameters, token: route.token)
                    return .handled
                }
            case .hostTypedAsync:
                router.register(host: host, ItemRoute.self, matching: matching, supportFragmentParams: fragment) { route, request in
                    await Task.yield()
                    received = Received(parameters: request.parameters, token: route.token)
                    return .handled
                }
            case .typedDictionary:
                router.register(ItemRoute.self, matching: matching, supportFragmentParams: fragment) { route, parameters in
                    received = Received(parameters: parameters, token: route.token)
                }
            case .typedRequest:
                router.register(ItemRoute.self, matching: matching, supportFragmentParams: fragment) { route, request in
                    received = Received(parameters: request.parameters, token: route.token)
                    return .handled
                }
            case .typedAsync:
                router.register(ItemRoute.self, matching: matching, supportFragmentParams: fragment) { route, request in
                    await Task.yield()
                    received = Received(parameters: request.parameters, token: route.token)
                    return .handled
                }
            case .hostPathDictionary:
                router.register(host: host, path: path, matching: matching, supportFragmentParams: fragment) { parameters in
                    received = Received(parameters: parameters)
                }
            case .hostPathRequest:
                router.register(host: host, path: path, matching: matching, supportFragmentParams: fragment) { request in
                    received = Received(parameters: request.parameters)
                    return .handled
                }
            case .hostPathAsync:
                router.register(host: host, path: path, matching: matching, supportFragmentParams: fragment) { request in
                    await Task.yield()
                    received = Received(parameters: request.parameters)
                    return .handled
                }
            case .pathDictionary:
                router.register(path: path, matching: matching, supportFragmentParams: fragment) { parameters in
                    received = Received(parameters: parameters)
                }
            case .pathRequest:
                router.register(path: path, matching: matching, supportFragmentParams: fragment) { request in
                    received = Received(parameters: request.parameters)
                    return .handled
                }
            case .pathAsync:
                router.register(path: path, matching: matching, supportFragmentParams: fragment) { request in
                    await Task.yield()
                    received = Received(parameters: request.parameters)
                    return .handled
                }
        }
        let handled = try await router.handle(#require(URL(string: address)))
        #expect(handled == (received != nil))
        return received
    }

    @Test(arguments: Form.allCases) func `exact matching rejects a longer path`(_ form: Form) async throws {
        #expect(try await routed(form, "https://example.com/items/7/more", matching: .exact) == nil)
        #expect(try await routed(form, "https://example.com/items/7/more", matching: .prefix) != nil)
        #expect(try await routed(form, "https://example.com/items/7", matching: .exact) != nil)
    }

    @Test(arguments: Form.allCases) func `fragment parameters are delivered only when enabled`(_ form: Form) async throws {
        let address = "https://example.com/items/7?q=1#r?token=a"
        let enabled = Received(parameters: ["q": "1", "token": "a"], token: form.isTyped ? "a" : nil)
        #expect(try await routed(form, address, supportFragmentParams: true) == enabled)
        #expect(try await routed(form, address, supportFragmentParams: false) == Received(parameters: ["q": "1"]))
    }
}
