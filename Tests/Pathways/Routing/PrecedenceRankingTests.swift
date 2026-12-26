import Foundation
import Pathways
import Testing

@MainActor struct PrecedenceRankingTests {
    private struct ProductRoute: Pathway {
        static let pattern = "/products/:id"
        let id: Int
    }

    private struct SectionRoute: Pathway {
        static let pattern = "/:section/42"
        let section: String
    }

    /// Registrations that all match `https://example.com/products/42`.
    private enum Kind: CaseIterable {
        case shortLiteral
        case leadingPlaceholder
        case exactPlaceholder
        case literal
        case hostPlaceholder
        case firstEqual
        case secondEqual
    }

    @Test(arguments: [false, true])
    func `declined URLs visit every match in precedence order`(reversed: Bool) throws {
        var router = PathwayRouter()
        router.baseHost = "example.com"
        var visited: [String] = []
        var equalRegistrations = 0
        for kind in reversed ? Kind.allCases.reversed() : Kind.allCases {
            switch kind {
                case .shortLiteral:
                    router.register(path: "/products") { _ in
                        visited.append("short literal")
                        return .declined
                    }
                case .leadingPlaceholder:
                    router.register(SectionRoute.self) { _, _ in
                        visited.append("leading placeholder")
                        return .declined
                    }
                case .exactPlaceholder:
                    router.register(ProductRoute.self, matching: .exact) { _, _ in
                        visited.append("exact placeholder")
                        return .declined
                    }
                case .literal:
                    router.register(path: "/products/42") { _ in
                        visited.append("literal")
                        return .declined
                    }
                case .hostPlaceholder:
                    router.register(host: "example.com", ProductRoute.self) { _, _ in
                        visited.append("host placeholder")
                        return .declined
                    }
                case .firstEqual,
                     .secondEqual:
                    // Equally specific registrations are named in registration order.
                    equalRegistrations += 1
                    let label = "equal \(equalRegistrations)"
                    router.register(ProductRoute.self) { _, _ in
                        visited.append(label)
                        return .declined
                    }
            }
        }

        #expect(try router.handle(#require(URL(string: "https://example.com/products/42"))) == false)
        #expect(visited == [
            "literal",
            "exact placeholder",
            "host placeholder",
            "equal 1",
            "equal 2",
            "short literal",
            "leading placeholder"
        ])
    }
}
