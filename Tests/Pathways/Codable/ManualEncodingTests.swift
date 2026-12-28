import Foundation
import Pathways
import Testing

/// Hand-written `encode(to:)` methods get the same results as synthesized ones.
struct ManualEncodingTests {
    enum CodingKeys: String, CodingKey { case id, tab, t }

    /// Encodes an optional field without checking it for `nil` first.
    struct ExplicitNilRoute: PathwayEncodable {
        static let pattern = "/items/:id"
        let id: Int?
        let tab: String?

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(id, forKey: .id)
            try container.encode(tab, forKey: .tab)
        }
    }

    struct EncodeNilRoute: PathwayEncodable {
        static let pattern = "/items"

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeNil(forKey: .tab)
            try container.encode(1, forKey: .t)
        }
    }

    @propertyWrapper struct Wrapped: Encodable {
        var wrappedValue: Int?

        func encode(to encoder: any Encoder) throws {
            var container = encoder.singleValueContainer()
            try container.encode(wrappedValue)
        }
    }

    struct WrapperRoute: PathwayEncodable {
        static let pattern = "/items"
        @Wrapped var tab: Int?
    }

    struct WrapperPlaceholderRoute: PathwayEncodable {
        static let pattern = "/items/:id"
        @Wrapped var id: Int?
    }

    struct OptionalElementsRoute: PathwayEncodable {
        static let pattern = "/items"
        let t: [Int?]
    }

    @Test func `an explicit nil query field is omitted`() throws {
        #expect(try PathwayEncoder.shared.encode(ExplicitNilRoute(id: 1, tab: nil)) == "/items/1")
        #expect(try PathwayEncoder.shared.encode(ExplicitNilRoute(id: 1, tab: "a")) == "/items/1?tab=a")
        #expect(try PathwayEncoder.shared.encode(EncodeNilRoute()) == "/items?t=1")
        #expect(try PathwayEncoder.shared.encode(WrapperRoute(tab: Wrapped(wrappedValue: nil))) == "/items")
        #expect(try PathwayEncoder.shared.encode(WrapperRoute(tab: Wrapped(wrappedValue: 2))) == "/items?tab=2")
    }

    @Test func `an explicit nil placeholder or array element throws`() {
        #expect(throws: PathwayError.notEncodable(key: "id", value: nil)) {
            try PathwayEncoder.shared.encode(ExplicitNilRoute(id: nil, tab: "a"))
        }
        #expect(throws: PathwayError.notEncodable(key: "id", value: nil)) {
            try PathwayEncoder.shared.encode(WrapperPlaceholderRoute(id: Wrapped(wrappedValue: nil)))
        }
        #expect(throws: PathwayError.notEncodable(key: "t", value: nil)) {
            try PathwayEncoder.shared.encode(OptionalElementsRoute(t: [1, nil]))
        }
    }

    struct Failure: Error {}

    struct FailingValue: Encodable {
        let value: Int

        func encode(to encoder: any Encoder) throws {
            guard value != 0 else {
                throw Failure()
            }
            try value.encode(to: encoder)
        }
    }

    struct RecoveringRoute: PathwayEncodable {
        static let pattern = "/items"
        let values: [Int]

        func encode(to encoder: any Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode("home", forKey: .tab)
            do {
                try container.encode(values.map(FailingValue.init), forKey: .t)
            } catch {
                try container.encode(9, forKey: .t)
            }
        }
    }

    /// Recovers inside the field's own type, not in the model.
    struct RecoveringValues: Encodable {
        let values: [Int]

        func encode(to encoder: any Encoder) throws {
            do {
                try values.map(FailingValue.init).encode(to: encoder)
            } catch {
                var container = encoder.singleValueContainer()
                try container.encode(9)
            }
        }
    }

    struct RecoveringFieldRoute: PathwayEncodable {
        static let pattern = "/items"
        let tab: LossyValues
        let t: RecoveringValues
    }

    /// Requests its fallback container before the array fails.
    struct EarlyContainerValues: Encodable {
        let fallback: [Int]?

        func encode(to encoder: any Encoder) throws {
            var single = encoder.singleValueContainer()
            var array = encoder.unkeyedContainer()
            do {
                try array.encode(1)
                try array.encode(FailingValue(value: 0))
            } catch {
                try single.encode(fallback?.map(FailingValue.init))
            }
        }
    }

    struct EarlyContainerRoute: PathwayEncodable {
        static let pattern = "/items"
        let t: EarlyContainerValues
    }

    /// Replaces the array when it meets a nil.
    struct NilReplacingValues: Encodable {
        func encode(to encoder: any Encoder) throws {
            var array = encoder.unkeyedContainer()
            try array.encode(1)
            do {
                try array.encodeNil()
            } catch {
                var container = encoder.singleValueContainer()
                try container.encode(9)
            }
        }
    }

    struct NilReplacingRoute: PathwayEncodable {
        static let pattern = "/items"
        let t: NilReplacingValues
    }

    /// Skips the elements that fail, as `try?` in a loop does.
    struct LossyValues: Encodable {
        let values: [Int]

        func encode(to encoder: any Encoder) throws {
            var container = encoder.unkeyedContainer()
            for value in values {
                try? container.encode(FailingValue(value: value))
            }
        }
    }

    struct LossyRoute: PathwayEncodable {
        static let pattern = "/items"
        let t: LossyValues
    }

    @Test func `an array that fails to encode leaves no elements`() throws {
        #expect(try PathwayEncoder.shared.encode(RecoveringRoute(values: [1, 2, 0])) == "/items?tab=home&t=9")
        #expect(try PathwayEncoder.shared.encode(RecoveringRoute(values: [1, 2])) == "/items?tab=home&t=1&t=2")
    }

    @Test func `a field that replaces its failed array leaves no elements`() throws {
        let route = RecoveringFieldRoute(tab: LossyValues(values: [5, 0]), t: RecoveringValues(values: [1, 0]))
        #expect(try PathwayEncoder.shared.encode(route) == "/items?tab=5&t=9")
        let valid = RecoveringFieldRoute(tab: LossyValues(values: [5, 0]), t: RecoveringValues(values: [1, 2]))
        #expect(try PathwayEncoder.shared.encode(valid) == "/items?tab=5&t=1&t=2")
    }

    @Test func `a container requested before the array failed replaces it too`() throws {
        func encode(_ fallback: [Int]?) throws -> String {
            try PathwayEncoder.shared.encode(EarlyContainerRoute(t: EarlyContainerValues(fallback: fallback)))
        }
        #expect(try encode([9]) == "/items?t=9")
        #expect(try encode(nil) == "/items")
        #expect(throws: (any Error).self) { try encode([0]) }
    }

    @Test func `a field that replaces an array holding nil leaves no elements`() throws {
        #expect(try PathwayEncoder.shared.encode(NilReplacingRoute(t: NilReplacingValues())) == "/items?t=9")
    }

    @Test func `an array can skip the elements that fail`() throws {
        #expect(try PathwayEncoder.shared.encode(LossyRoute(t: LossyValues(values: [1, 0, 2]))) == "/items?t=1&t=2")
    }
}
