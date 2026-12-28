import Foundation

/// A value-based router that dispatches URLs to registered handlers.
///
/// Register typed ``Pathway`` route models or path handlers, then
/// call `handle(_:)` for each incoming URL.
public struct PathwayRouter: PathwaysProviding {

    /// The host accepted by registrations that do not specify their own host.
    ///
    /// Set this before handling web URLs with hostless registrations.
    ///
    /// URLs whose host equals this one are admitted, along with those for hosts
    /// that registrations declare. URLs without a host, such as
    /// `myapp:///products/42`, are admitted only while this is empty.
    public var baseHost: String = "" {
        didSet {
            normalizedBaseHost = baseHost.lowercased()
        }
    }

    /// The URL schemes accepted by every registration, compared case-insensitively.
    ///
    /// The default, `nil`, accepts any scheme. Set this to `["https"]` to
    /// ignore the same paths delivered through other schemes.
    public var allowedSchemes: Set<String>? {
        didSet {
            normalizedSchemes = allowedSchemes.map { Set($0.map { $0.lowercased() }) }
        }
    }

    /// The handler for admitted URLs that no registration handles.
    ///
    /// The fallback receives the request when no registration matches the
    /// URL or every matching handler declines, so `handle(_:)` returns
    /// `true`. It does not run for URLs without a scheme, URLs rejected by
    /// ``allowedSchemes``, or URLs whose host is not admitted, nor after a
    /// decode error. Its request does not include fragment parameters. `nil`,
    /// the default, disables it.
    ///
    /// While ``baseHost`` is empty, the fallback also receives URLs without a
    /// host, including `mailto:`, `javascript:`, and `file:` URLs. Restrict
    /// ``allowedSchemes`` before opening its URL elsewhere.
    public var fallback: (@MainActor @Sendable (PathwayRequest) -> Void)?

    /// The registered handlers, in registration order
    private var handlers: [(id: PathwayRegistrationID, handler: any PathwayHandling)] = []

    /// The lowercased hosts declared by host-specific registrations.
    private var hosts: Set<String> = []

    /// ``baseHost``, lowercased once rather than for each URL.
    private var normalizedBaseHost = ""

    /// ``allowedSchemes``, lowercased once rather than for each URL.
    private var normalizedSchemes: Set<String>?

    /// Creates a routing center with no registered handlers and an empty base host.
    public init() {}

    /// Registers a typed handler.
    ///
    /// Prefer the ``PathwaysProviding`` conveniences, which supply defaults
    /// for `host`, `matching`, and `supportFragmentParams`, and accept
    /// synchronous and asynchronous request handlers as well as handlers that
    /// receive the parameter dictionary, which always handle the URL.
    ///
    /// - Parameters:
    ///   - host: The URL host the handler accepts, compared case-insensitively,
    ///     or `nil` for a hostless registration.
    ///   - type: The route model whose ``PathwayPatternProvider/pattern`` is
    ///     matched and decoded.
    ///   - matching: The policy used to match the route.
    ///   - supportFragmentParams: Whether to merge query items following a
    ///     fragment route into the request's parameters and query items, and decode
    ///     the route's query fields from them.
    ///   - handler: The main-actor handler invoked with the decoded route and
    ///     the request. Return ``PathwayHandlerResult/declined`` to let the
    ///     next most specific matching registration handle the URL.
    /// - Returns: An identifier that ``unregister(_:)`` accepts to remove
    ///   this registration.
    /// - Important: A hostless registration can handle URLs whose host equals
    ///   ``baseHost`` or a host declared by another registration, and URLs
    ///   without a host while ``baseHost`` is empty.
    @discardableResult
    public mutating func register<T: Pathway>(
        host: String?,
        _: T.Type,
        matching: PathwayMatchPolicy,
        supportFragmentParams: Bool,
        handler: PathwayHandler<T>
    ) -> PathwayRegistrationID {
        append(PathwayPatternHandler(
            host: host,
            matching: matching,
            supportFragmentParams: supportFragmentParams,
            handler
        ))
    }

    /// Registers a path handler.
    ///
    /// Prefer the ``PathwaysProviding`` conveniences, which supply defaults
    /// for `host`, `matching`, and `supportFragmentParams`, and accept
    /// synchronous and asynchronous request handlers as well as handlers that
    /// receive the parameter dictionary, which always handle the URL.
    ///
    /// - Parameters:
    ///   - host: The URL host the handler accepts, compared case-insensitively,
    ///     or `nil` for a hostless registration.
    ///   - path: The path the handler accepts.
    ///   - matching: The policy used to match the path.
    ///   - supportFragmentParams: Whether to merge query items following a
    ///     fragment route into the request's parameters and query items.
    ///   - handler: The main-actor handler invoked with the request. Return
    ///     ``PathwayHandlerResult/declined`` to let the next most specific
    ///     matching registration handle the URL.
    /// - Returns: An identifier that ``unregister(_:)`` accepts to remove
    ///   this registration.
    /// - Important: A hostless registration can handle URLs whose host equals
    ///   ``baseHost`` or a host declared by another registration, and URLs
    ///   without a host while ``baseHost`` is empty.
    @discardableResult
    public mutating func register(
        host: String?,
        path: String,
        matching: PathwayMatchPolicy,
        supportFragmentParams: Bool,
        handler: PathwayHandler<Void>
    ) -> PathwayRegistrationID {
        append(PathwayPathHandler(
            host: host,
            path: path,
            matching: matching,
            supportFragmentParams: supportFragmentParams,
            handler: handler
        ))
    }

    private mutating func append(_ handler: any PathwayHandling) -> PathwayRegistrationID {
        let id = PathwayRegistrationID()
        handlers.append((id, handler))
        if let host = handler.host {
            hosts.insert(host)
        }
        return id
    }

    /// Handles a URL with the best matching registered synchronous handler.
    ///
    /// - Parameter url: The incoming URL to route.
    /// - Returns: `true` if a handler or the ``fallback`` handled the URL;
    ///   otherwise, `false` when the URL has no scheme or its scheme is not
    ///   allowed, its host is neither ``baseHost`` nor declared by a
    ///   registration, or no handler matches or every matching handler
    ///   declines and there is no fallback. A URL without a host, such as
    ///   `myapp:///products/42`, is considered only by hostless registrations,
    ///   and only while ``baseHost`` is empty.
    /// - Throws: Any error thrown while decoding a matching typed route. A
    ///   decode error stops routing rather than falling through. Throws
    ///   ``PathwayRouterError/asyncHandlerRequiresAsyncHandle`` instead of
    ///   skipping an asynchronous handler it selects; route such URLs with
    ///   the async `handle(_:)`.
    /// - Important: When several handlers match, Pathways selects the most
    ///   specific one. At the first path component where two patterns differ,
    ///   a literal beats a `:` placeholder; otherwise the longer pattern wins,
    ///   then exact matching beats prefix matching, then a host-specific
    ///   registration beats a hostless one. Equally specific registrations
    ///   keep the first one registered. When the selected handler returns
    ///   ``PathwayHandlerResult/declined``, routing falls through to the next
    ///   handler in that order.
    @MainActor public func handle(_ url: URL) throws -> Bool {
        guard let candidates = candidates(for: url) else {
            return false
        }
        for match in candidates.matches {
            guard !match.handler.isAsync else {
                throw PathwayRouterError.asyncHandlerRequiresAsyncHandle
            }
            if try match.handler.handle(candidates.parts, matchedBy: match.matcher) == .handled {
                return true
            }
        }
        return runFallback(for: candidates.parts)
    }

    /// Handles a URL with the best matching registered handler, awaiting it
    /// when it is asynchronous.
    ///
    /// This runs synchronous and asynchronous handlers alike, with the same
    /// precedence, fall-through, and ``fallback`` as the synchronous
    /// `handle(_:)`.
    ///
    /// - Parameter url: The incoming URL to route.
    /// - Returns: `true` if a handler or the ``fallback`` handled the URL;
    ///   otherwise, `false` when the URL has no scheme or its scheme is not
    ///   allowed, its host is neither ``baseHost`` nor declared by a
    ///   registration, or no handler matches or every matching handler
    ///   declines and there is no fallback.
    /// - Throws: Any error thrown while decoding a matching typed route. A
    ///   decode error stops routing rather than falling through.
    @MainActor public func handle(_ url: URL) async throws -> Bool {
        guard let candidates = candidates(for: url) else {
            return false
        }
        for match in candidates.matches {
            let result = try await match.handler.handle(candidates.parts, matchedBy: match.matcher)
            if result == .handled {
                return true
            }
        }
        return runFallback(for: candidates.parts)
    }

    /// Returns the handlers matching an admitted URL, most specific first,
    /// or `nil` when its scheme or host is rejected.
    private func candidates(for url: URL) -> Candidates? {
        // A URL without a scheme, such as //example.com/a, is never admitted.
        guard let scheme = url.scheme?.lowercased() else {
            return nil
        }
        if let normalizedSchemes, !normalizedSchemes.contains(scheme) {
            return nil
        }

        let host: String?
        if let urlHost = url.host?.lowercased(), !urlHost.isEmpty {
            guard urlHost == normalizedBaseHost || hosts.contains(urlHost) else {
                return nil
            }
            host = urlHost
        } else {
            // A custom-scheme URL such as myapp:///products/42 has no host.
            // One whose escapes are not valid UTF-8 appears only when encoded.
            guard baseHost.isEmpty, url.host(percentEncoded: true)?.isEmpty ?? true else {
                return nil
            }
            host = nil
        }

        let parts = PathwayURLParts(url: url)
        // Read each matcher once, because typed patterns are computed.
        var matches: [Match] = []
        for (_, handler) in handlers {
            if let handlerHost = handler.host, handlerHost != host {
                continue
            }
            let matcher = handler.matcher
            if matcher.matches(parts) {
                matches.append(Match(handler: handler, matcher: matcher))
            }
        }
        // Equally specific handlers keep the first one registered.
        let ranked = matches.enumerated().sorted { lhs, rhs in
            if lhs.element.isMoreSpecific(than: rhs.element) {
                return true
            }
            if rhs.element.isMoreSpecific(than: lhs.element) {
                return false
            }
            return lhs.offset < rhs.offset
        }
        return Candidates(parts: parts, matches: ranked.map(\.element))
    }

    @MainActor private func runFallback(for parts: PathwayURLParts) -> Bool {
        guard let fallback else {
            return false
        }
        fallback(parts.request(supportFragmentParams: false))
        return true
    }

    /// The handlers matching a URL, most specific first.
    private struct Candidates {
        let parts: PathwayURLParts
        let matches: [Match]
    }

    /// A handler that matched a URL, with the matcher it matched with.
    private struct Match {
        let handler: any PathwayHandling
        let matcher: PathwayMatcher

        /// Returns whether this match should win over another for the same URL.
        ///
        /// Equally specific patterns prefer a host-specific registration.
        func isMoreSpecific(than other: Match) -> Bool {
            if matcher.isMoreSpecific(than: other.matcher) {
                return true
            }
            if other.matcher.isMoreSpecific(than: matcher) {
                return false
            }
            return handler.host != nil && other.handler.host == nil
        }
    }

    /// Removes one registration.
    ///
    /// Other registrations, including those for the same pattern, stay
    /// registered. Removing the last registration for a host also stops the
    /// router from admitting that host, so hostless registrations and the
    /// ``fallback`` no longer receive its URLs unless it is the ``baseHost``.
    /// Unregistering an unknown or already-removed identifier does nothing.
    /// Copies of the router are unaffected.
    ///
    /// - Parameter registration: The identifier returned when registering.
    public mutating func unregister(_ registration: PathwayRegistrationID) {
        handlers.removeAll { $0.id == registration }
        hosts = Set(handlers.compactMap(\.handler.host))
    }

    /// Removes every registered handler.
    ///
    /// This does not change ``baseHost``, ``allowedSchemes``, or ``fallback``.
    public mutating func reset() {
        handlers.removeAll()
        hosts.removeAll()
    }

    /// Returns the patterns declared by registered handlers.
    ///
    /// - Returns: Registered patterns in ascending lexical order.
    public func registeredPatterns() -> [String] {
        handlers.map(\.handler.pattern).sorted()
    }

    /// Returns the exact hosts declared by host-specific registrations.
    ///
    /// - Returns: Registered hosts, lowercased, in ascending lexical order. This does not
    ///   include ``baseHost``.
    public func registeredHosts() -> [String] {
        handlers.compactMap(\.handler.host).sorted()
    }
}
