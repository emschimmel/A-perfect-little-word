import Foundation

enum SaveTimestamp {
    /// Canonical metadata timestamp format: UTC ISO-8601 with microseconds.
    static func string(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        let whole = floor(date.timeIntervalSince1970)
        let micros = Int((date.timeIntervalSince1970 - whole) * 1_000_000)
        return formatter.string(from: Date(timeIntervalSince1970: whole)) + String(format: ".%06dZ", micros)
    }

    static func date(from value: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }
}
