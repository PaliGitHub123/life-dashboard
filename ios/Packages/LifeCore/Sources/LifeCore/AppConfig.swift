import Foundation

/// Configuration values. The numbers live in `shared/config/defaults.json`,
/// never in code — the app and the tests load them from there.
public struct AppConfig: Codable, Equatable, Sendable {
    public struct XPValues: Codable, Equatable, Sendable {
        public var miniStart: Int
        public var focusRound15: Int
        public var focusRound25: Int
        public var questSmall: Int
        public var questMedium: Int
        public var questLarge: Int
        public var habitChecked: Int
    }

    public struct WeeklyGoals: Codable, Equatable, Sendable {
        public var focusRounds: Int
        public var recoveryBlocks: Int
        public var coupleBlocks: Int
    }

    public struct FocusMode: Codable, Equatable, Sendable {
        public var focus: Int
        public var `break`: Int
    }

    public struct FocusConfig: Codable, Equatable, Sendable {
        public var defaultMode: String
        public var modes: [String: FocusMode]
        public var miniStartMinutes: Int
    }

    public var xp: XPValues
    public var xpPerCoin: Int
    public var levelBase: Int
    public var weeklyGoals: WeeklyGoals
    public var focus: FocusConfig

    public static func load(from url: URL) throws -> AppConfig {
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(AppConfig.self, from: data)
    }
}
