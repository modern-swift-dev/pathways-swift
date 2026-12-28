import Foundation

extension URL {

    /// The standard query items. `URLComponents.queryItems` would drop a
    /// leading byte-order mark.
    static func pathwayQueryItems(of urlComponents: URLComponents) -> [URLQueryItem] {
        (urlComponents.percentEncodedQueryItems ?? []).map { item in
            URLQueryItem(name: item.name.pathwayPercentDecoded ?? "", value: item.value?.pathwayPercentDecoded)
        }
    }

    /// The query items following a fragment route, such as `#/route?a=1`.
    /// A value that is not valid UTF-8 is `nil`, as in a standard query item.
    static func pathwayFragmentQueryItems(in fragment: String?) -> [URLQueryItem] {
        var items: [URLQueryItem] = []
        forEachFragmentParameter(in: fragment) { name, value in
            items.append(URLQueryItem(name: name, value: value))
        }
        return items
    }

    private static func forEachFragmentParameter(in fragment: String?, _ body: (String, String?) -> Void) {
        guard let fragment, let separator = fragment.firstIndex(of: "?") else {
            return
        }
        let query = fragment[fragment.index(after: separator)...]
        for pair in query.split(separator: "&") {
            // A name without "=" is a flag without a value. Any further "=",
            // such as Base64 padding, belongs to the value.
            let equals = pair.firstIndex(of: "=") ?? pair.endIndex
            let encodedName = pair[..<equals]
            let encodedValue = equals == pair.endIndex ? nil : pair[pair.index(after: equals)...]
            guard !encodedName.isEmpty, let name = encodedName.pathwayPercentDecoded else {
                continue
            }
            body(name, encodedValue?.pathwayPercentDecoded)
        }
    }

}

extension Sequence<URLQueryItem> {

    /// Return a dictionary for the current array of items.
    ///
    /// Items without a value map to an empty string, and the last repeated name wins.
    var asDictionary: [String: String] {
        reduce(into: [String: String]()) { partialResult, item in
            partialResult[item.name] = item.value ?? ""
        }
    }
}
