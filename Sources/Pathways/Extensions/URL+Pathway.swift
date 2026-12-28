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
        return decodedComponents(of: path)
    }

    /// The components of a fragment route, the first of which keeps its `#`,
    /// or none when the URL has no fragment. An empty fragment is a route too.
    static func pathwayFragmentComponents(of urlComponents: URLComponents) -> [String] {
        guard let fragment = urlComponents.percentEncodedFragment else {
            return []
        }
        return decodedComponents(of: "#" + fragment.prefix { $0 != "?" })
    }

    /// Splits on slashes, ignoring a single trailing one.
    private static func decodedComponents(of path: String) -> [String] {
        var components = path.split(separator: "/", omittingEmptySubsequences: false)
        if components.last == "" {
            components.removeLast()
        }
        return components.map { String($0).removingPercentEncoding ?? String($0) }
    }

}
