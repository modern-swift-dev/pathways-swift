import Foundation

/// The parts of a URL that routing reads, parsed once per routed URL.
struct PathwayURLParts {

    /// The URL as passed to `handle(_:)`.
    let url: URL

    /// The decoded path components.
    let pathComponents: [String]

    /// The decoded path components, followed by a fragment route's components.
    let pathAndFragmentComponents: [String]

    /// The standard query items, in URL order.
    let queryItems: [URLQueryItem]

    /// The query items following a fragment route, in URL order.
    let fragmentQueryItems: [URLQueryItem]

    init(url: URL) {
        let resolved = URLComponents(url: url, resolvingAgainstBaseURL: true)
        self.url = url
        pathComponents = resolved.map(URL.pathwayPathComponents) ?? []
        pathAndFragmentComponents = pathComponents + (resolved.map(URL.pathwayFragmentComponents) ?? [])
        queryItems = resolved.map(URL.pathwayQueryItems) ?? []
        fragmentQueryItems = URL.pathwayFragmentQueryItems(in: resolved?.percentEncodedFragment)
    }

    /// The standard query items followed, when supported, by fragment query items.
    func queryItems(supportFragmentParams: Bool) -> [URLQueryItem] {
        supportFragmentParams ? queryItems + fragmentQueryItems : queryItems
    }

    /// The request handed to a handler with the given fragment support.
    func request(supportFragmentParams: Bool) -> PathwayRequest {
        PathwayRequest(url: url, queryItems: queryItems(supportFragmentParams: supportFragmentParams))
    }
}
