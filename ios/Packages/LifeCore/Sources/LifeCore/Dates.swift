import Foundation

/// Date helpers, ported 1:1 from `web/src/rules/dates.ts`.
public enum Dates {
    public static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    /// Central timestamp function (needed for the later switch to hybrid logical clocks).
    public static func nowIso() -> String {
        isoFormatter.string(from: Date())
    }

    public static func parseIso(_ value: String) -> Date? {
        if let date = isoFormatter.date(from: value) { return date }
        let withoutFraction = ISO8601DateFormatter()
        withoutFraction.formatOptions = [.withInternetDateTime]
        if let date = withoutFraction.date(from: value) { return date }
        // Timestamps without timezone suffix (like the streak fixtures): local time.
        for format in ["yyyy-MM-dd'T'HH:mm:ss.SSS", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.dateFormat = format
            if let date = formatter.date(from: value) { return date }
        }
        return nil
    }

    /// Local date key 'YYYY-MM-DD' for an ISO timestamp or Date.
    public static func dateKey(_ value: Date) -> String {
        let components = Calendar.current.dateComponents([.year, .month, .day], from: value)
        return formatKey(components.year ?? 0, components.month ?? 1, components.day ?? 1)
    }

    public static func dateKey(iso: String) -> String {
        dateKey(parseIso(iso) ?? Date())
    }

    /// Parses 'YYYY-MM-DD' into a local Date at midnight.
    public static func parseDateKey(_ key: String) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    /// Shifts a date key by n days and returns the new key.
    public static func addDays(_ key: String, _ n: Int) -> String {
        guard let date = parseDateKey(key),
              let shifted = Calendar.current.date(byAdding: .day, value: n, to: date) else {
            return key
        }
        return dateKey(shifted)
    }

    /// Local weekday: 0 = Sunday .. 6 = Saturday (like JS `Date.getDay`).
    public static func weekday(_ key: String) -> Int {
        Calendar.current.component(.weekday, from: parseDateKey(key) ?? Date()) - 1
    }

    /// ISO week identifier like '2025-W49'.
    public static func isoWeekId(_ key: String) -> String {
        guard let date = parseDateKey(key) else { return "" }
        var calendar = Calendar(identifier: .iso8601)
        calendar.firstWeekday = 2
        let components = calendar.dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return String(format: "%04d-W%02d", components.yearForWeekOfYear ?? 0, components.weekOfYear ?? 0)
    }

    /// Monday of the ISO week containing the given date key.
    public static func weekStart(_ key: String) -> String {
        addDays(key, -weekdayMondayOffset(key))
    }

    /// Days since Monday (0 = Monday .. 6 = Sunday).
    public static func weekdayMondayOffset(_ key: String) -> Int {
        let sundayBased = weekday(key)
        return (sundayBased + 6) % 7
    }

    private static func formatKey(_ year: Int, _ month: Int, _ day: Int) -> String {
        String(format: "%04d-%02d-%02d", year, month, day)
    }
}
