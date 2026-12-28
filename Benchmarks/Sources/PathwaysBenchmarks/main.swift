import Foundation
import Pathways

// Times the routing and coding hot paths. Each guard compares two
// measurements from the same run, so it holds on any machine, and a failed
// guard exits with a nonzero status.

struct ProductRoute: Pathway {
    static let pattern = "/products/:id"
    let id: Int
    var ref: String?
    var at: Date?
}

@MainActor enum Benchmarks {
    private static var failures: [String] = []

    static func run() throws {
        let plain = try url("https://example.com/products/42?ref=mail")
        let wholeSecondDate = try url("https://example.com/products/42?at=2023-11-14T22:13:20Z")
        let fractionalDate = try url("https://example.com/products/42?at=2023-11-14T22:13:20.123Z")

        let noDate = try measure("decode, no date", iterations: 20000) {
            _ = try PathwayDecoder.shared.decode(ProductRoute.self, from: plain)
        }
        try measure("decode, whole-second date", iterations: 20000) {
            _ = try PathwayDecoder.shared.decode(ProductRoute.self, from: wholeSecondDate)
        }
        let withDate = try measure("decode, fractional date", iterations: 20000) {
            _ = try PathwayDecoder.shared.decode(ProductRoute.self, from: fractionalDate)
        }
        check(withDate < noDate * 4, "A date makes decoding 4x slower or more.")

        let route = ProductRoute(id: 42, ref: "mail", at: Date(timeIntervalSince1970: 1_700_000_000.123))
        let encoding = try measure("encode, fractional date", iterations: 20000) {
            _ = try PathwayEncoder.shared.encode(route)
        }
        check(encoding < withDate * 4, "Encoding a route costs over 4x more than decoding it.")

        let alone = try measureTypedRouting(besides: 0)
        let among100 = try measureTypedRouting(besides: 100)
        check(among100 < alone * 5, "Routing among 100 other registrations costs over 5x more than routing alone.")

        let declines100 = try measureDeclines(100)
        let declines1000 = try measureDeclines(1000)
        check(declines1000 < declines100 * 30, "Falling through 10x more declining handlers costs over 30x more.")

        let rejection10 = try measureHostRejection(10)
        let rejection1000 = try measureHostRejection(1000)
        check(rejection1000 < rejection10 * 4, "Rejecting a host costs over 4x more with 100x more hosts.")

        guard failures.isEmpty else {
            print("\nRegressions:")
            failures.forEach { print("- \($0)") }
            exit(1)
        }
        print("\nNo regressions.")
    }

    private static func measureTypedRouting(besides count: Int) throws -> Double {
        var router = PathwayRouter()
        router.baseHost = "example.com"
        for index in 0 ..< count {
            router.register(path: "/section\(index)/page", matching: .exact) { _ in .handled }
        }
        router.register(ProductRoute.self) { _, _ in .handled }
        let url = try url("https://example.com/products/42?ref=mail")
        return try measure("handle typed, \(count) other registrations", iterations: 20000) {
            _ = try router.handle(url)
        }
    }

    private static func measureDeclines(_ count: Int) throws -> Double {
        var router = PathwayRouter()
        router.baseHost = "example.com"
        for _ in 0 ..< count {
            router.register(path: "/products") { _ in .declined }
        }
        let url = try url("https://example.com/products/42")
        return try measure("handle, \(count) declining registrations", iterations: 200_000 / count) {
            _ = try router.handle(url)
        }
    }

    private static func measureHostRejection(_ count: Int) throws -> Double {
        var router = PathwayRouter()
        for index in 0 ..< count {
            router.register(host: "host\(index).example", path: "/a") { _ in .handled }
        }
        let url = try url("https://unknown.example/a")
        return try measure("handle, unknown host, \(count) hosts", iterations: 50000) {
            _ = try router.handle(url)
        }
    }

    /// Prints and returns the median time per iteration, in microseconds.
    @discardableResult
    private static func measure(_ name: String, iterations: Int, _ body: () throws -> Void) throws -> Double {
        var samples: [Double] = []
        for _ in 0 ..< 5 {
            let duration = try ContinuousClock().measure {
                for _ in 0 ..< iterations {
                    try body()
                }
            }
            let microseconds = Double(duration.components.seconds) * 1e6 + Double(duration.components.attoseconds) / 1e12
            samples.append(microseconds / Double(iterations))
        }
        let median = samples.sorted()[samples.count / 2]
        print("\(name.padding(toLength: 44, withPad: " ", startingAt: 0)) \(String(format: "%9.2f", median)) µs")
        return median
    }

    private static func check(_ condition: Bool, _ failure: String) {
        if !condition {
            failures.append(failure)
        }
    }

    private static func url(_ string: String) throws -> URL {
        guard let url = URL(string: string) else {
            throw URLError(.badURL)
        }
        return url
    }
}

try Benchmarks.run()
