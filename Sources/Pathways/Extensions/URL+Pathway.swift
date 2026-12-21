import Foundation

extension CharacterSet {
    static let pathwayComponentAllowed = urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
    /// A literal `+` would read as a space to many servers, so it is escaped too.
    static let pathwayQueryAllowed = urlQueryAllowed.subtracting(CharacterSet(charactersIn: "&=+#"))
}

extension URL {

    /// Split before decoding so escaped delimiters remain part of their value.
    static func pathwayPathComponents(of urlComponents: URLComponents) -> [String] {
        var path = urlComponents.percentEncodedPath
        if path.hasPrefix("//") {
            path.removeFirst()
        }
        if path.hasPrefix("/") {
            path.removeFirst()
        }
        var components = path.split(separator: "/", omittingEmptySubsequences: false)
        if components.last == "" {
            components.removeLast()
        }
        return components.map(decoded)
    }

    /// The components of a fragment route, the first of which keeps its `#`.
    static func pathwayFragmentComponents(of urlComponents: URLComponents) -> [String] {
        guard let route = urlComponents.percentEncodedFragment?
            .split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false).first, !route.isEmpty else {
            return []
        }
        return ("#" + route).split(separator: "/", omittingEmptySubsequences: false).map(decoded)
    }

    private static func decoded(_ component: Substring) -> String {
        String(component).removingPercentEncoding ?? String(component)
    }

}
