import Foundation

/// Identifies one registration so it can be removed with
/// ``PathwaysProviding/unregister(_:)``.
///
/// Every registration receives a distinct identifier, including across copies
/// of a router.
public struct PathwayRegistrationID: Hashable, Sendable {
    private let rawValue = UUID()

    /// Creates a distinct identifier.
    ///
    /// Routers create identifiers when registering, so only a custom
    /// ``PathwaysProviding`` router needs this.
    public init() {}
}
