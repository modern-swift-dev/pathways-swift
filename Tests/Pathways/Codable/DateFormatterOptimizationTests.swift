import Foundation
@testable import Pathways
import Testing

struct DateFormatterOptimizationTests {
    @Test func `whole seconds omit the fraction`() {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(ISO8601DateFormatter.pathwayString(from: date) == "2023-11-14T22:13:20Z")
        #expect(ISO8601DateFormatter.pathwayDate(from: "2023-11-14T22:13:20Z") == date)
        #expect(ISO8601DateFormatter.pathwayDate(from: "2023-11-14T23:13:20+01:00") == Date(timeIntervalSince1970: 1_700_000_000))
        #expect(ISO8601DateFormatter.pathwayDate(from: "invalid") == nil)
    }

    @Test func `fractional seconds round trip with millisecond precision`() throws {
        let exact = Date(timeIntervalSince1970: 1_700_000_000.75)
        #expect(ISO8601DateFormatter.pathwayString(from: exact) == "2023-11-14T22:13:20.750Z")
        #expect(ISO8601DateFormatter.pathwayDate(from: "2023-11-14T22:13:20.750Z") == exact)

        let millisecond = Date(timeIntervalSince1970: 1_700_000_000.123)
        let decoded = try #require(ISO8601DateFormatter.pathwayString(from: millisecond).flatMap(ISO8601DateFormatter.pathwayDate))
        #expect(abs(decoded.timeIntervalSince(millisecond)) < 0.000_5)
    }

    @Test(arguments: [
        (1_700_000_000.123, "2023-11-14T22:13:20.123Z"),
        (1_700_000_000.0015, "2023-11-14T22:13:20.002Z"),
        (1_700_000_000.0004, "2023-11-14T22:13:20Z"),
        (1_700_000_000.9996, "2023-11-14T22:13:21Z"),
        (-0.25, "1969-12-31T23:59:59.750Z")
    ])
    func `dates are rounded to the nearest millisecond`(interval: TimeInterval, expected: String) {
        #expect(ISO8601DateFormatter.pathwayString(from: Date(timeIntervalSince1970: interval)) == expected)
    }

    @Test func `fractional and offset forms parse`() {
        #expect(ISO8601DateFormatter.pathwayDate(from: "2023-11-14T23:13:20.750+01:00") == Date(timeIntervalSince1970: 1_700_000_000.75))
    }

    @Test func `concurrent formatting and parsing preserves each date`() async {
        let succeeded = await withTaskGroup(of: Bool.self) { group in
            for index in 0 ..< 100 {
                group.addTask {
                    let date = Date(timeIntervalSince1970: 1_700_000_000 + Double(index) / 4)
                    let string = ISO8601DateFormatter.pathwayString(from: date)
                    return string.flatMap(ISO8601DateFormatter.pathwayDate) == date
                }
            }
            for await success in group where !success {
                return false
            }
            return true
        }
        #expect(succeeded)
    }
}
