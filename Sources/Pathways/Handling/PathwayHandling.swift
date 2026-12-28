import Foundation

/// A protocol for the handlers
protocol PathwayHandling: Sendable {

    /// The pattern
    var pattern: String { get }

    /// The host, or `nil` for a hostless handler, which a URL without a host
    /// can reach.
    var host: String? { get }

    /// The matcher for the handler's current pattern
    var matcher: PathwayMatcher { get }

    /// Whether only the async router `handle(_:)` can run this handler
    var isAsync: Bool { get }

    /// Execute the logic of a synchronous handler, reporting whether it handled the URL
    /// - parameter matcher: The matcher that matched the URL. The handler's
    ///   current pattern may have changed since.
    @MainActor func handle(_ parts: PathwayURLParts, matchedBy matcher: PathwayMatcher) throws -> PathwayHandlerResult

    /// Execute the logic of any handler, reporting whether it handled the URL
    /// - parameter matcher: The matcher that matched the URL. The handler's
    ///   current pattern may have changed since.
    @MainActor func handle(_ parts: PathwayURLParts, matchedBy matcher: PathwayMatcher) async throws -> PathwayHandlerResult
}
