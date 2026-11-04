import Foundation

/// Format styles are Sendable values, so dates are parsed and formatted
/// without a shared formatter or a lock.
extension ISO8601DateFormatter {
    private static let wholeSecondStyle = Date.ISO8601FormatStyle()
    private static let fractionalStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// Whole seconds keep the short form; other dates keep milliseconds.
    static func pathwayString(from date: Date) -> String {
        let interval = date.timeIntervalSince1970
        guard interval.rounded(.down) != interval else {
            return wholeSecondStyle.format(date)
        }
        // Format styles truncate fractional seconds, so round to milliseconds
        // here and append them to the whole-second form, which ends in "Z".
        let milliseconds = (interval * 1000).rounded()
        let seconds = (milliseconds / 1000).rounded(.down)
        let fraction = String(Int(milliseconds - seconds * 1000) + 1000).dropFirst()
        return "\(wholeSecondStyle.format(Date(timeIntervalSince1970: seconds)).dropLast()).\(fraction)Z"
    }

    /// Accepts either form, with any time zone offset.
    static func pathwayDate(from string: String) -> Date? {
        (try? fractionalStyle.parse(string)) ?? (try? wholeSecondStyle.parse(string))
    }
}
