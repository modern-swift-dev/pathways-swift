import Foundation

/// Format styles are Sendable values, so dates are parsed and formatted
/// without a shared formatter or a lock.
extension ISO8601DateFormatter {
    private static let wholeSecondStyle = Date.ISO8601FormatStyle()
    private static let fractionalStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// Rounds to the nearest millisecond. Dates that round to a whole second
    /// keep the short form; other dates keep milliseconds.
    static func pathwayString(from date: Date) -> String {
        // Format styles truncate fractional seconds, so round to milliseconds
        // here and append them to the whole-second form, which ends in "Z".
        let milliseconds = (date.timeIntervalSince1970 * 1000).rounded()
        let seconds = (milliseconds / 1000).rounded(.down)
        let whole = wholeSecondStyle.format(Date(timeIntervalSince1970: seconds))
        let fraction = Int(milliseconds - seconds * 1000)
        guard fraction != 0 else {
            return whole
        }
        return "\(whole.dropLast()).\(String(fraction + 1000).dropFirst())Z"
    }

    /// Accepts either form, with any time zone offset.
    static func pathwayDate(from string: String) -> Date? {
        (try? fractionalStyle.parse(string)) ?? (try? wholeSecondStyle.parse(string))
    }
}
