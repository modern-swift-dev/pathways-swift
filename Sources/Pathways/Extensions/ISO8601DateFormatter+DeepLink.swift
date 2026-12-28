import Foundation

/// Format styles are Sendable values, so dates are parsed and formatted
/// without a shared formatter or a lock.
extension ISO8601DateFormatter {
    private static let wholeSecondStyle = Date.ISO8601FormatStyle()
    private static let fractionalStyle = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// Seconds since 1970 for the years 0000 through 9999, the only ones that
    /// ISO 8601 writes without a prior agreement on extra digits.
    private static let fourDigitYears = -62_167_219_200.0 ..< 253_402_300_800.0

    /// Rounds to the nearest millisecond. Dates that round to a whole second
    /// keep the short form; other dates keep milliseconds. Returns `nil`
    /// for a date outside ``fourDigitYears``, including one that is not finite.
    static func pathwayString(from date: Date) -> String? {
        // Format styles truncate fractional seconds, so round to milliseconds
        // here and append them to the whole-second form, which ends in "Z".
        let milliseconds = (date.timeIntervalSince1970 * 1000).rounded()
        guard fourDigitYears.contains(milliseconds / 1000) else {
            return nil
        }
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
        date(spanning: string, style: fractionalStyle) ?? date(spanning: string, style: wholeSecondStyle)
    }

    /// Unlike `parse(_:)`, rejects text that only starts with a date.
    private static func date(spanning string: String, style: Date.ISO8601FormatStyle) -> Date? {
        guard let match = try? style.consuming(string, startingAt: string.startIndex, in: string.startIndex ..< string.endIndex),
              match.upperBound == string.endIndex else {
            return nil
        }
        return match.output
    }
}
